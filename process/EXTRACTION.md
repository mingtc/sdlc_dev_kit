<!-- KIT-CLASS: KIT — the kit manifest. Names an installation's files ONLY as configuration seams. -->
# EXTRACTION.md — the kit manifest

**What travels, what you must configure, what is pinned in place, and what is still in debt.**
Read this **before** lifting this kit into another repository, and read it again when you re-cut a
kit **out** of yours.

**The premise, and the other door.** This file is the **manifest**: *"here is a working kit — what
do I copy, what do I edit, and what will bite me?"*. If instead you have **nothing but an idea and
an empty directory**, read **[`SEED.md`](SEED.md)** — the **you-have-nothing** path, an order of
operations where every step points at its authority. **`scripts/kit-init.sh` serves both doors**:
§ 1.3 below runs it after this file's copy-list, and SEED's step 2 runs it after the same one.

Sections 1–3 are the manifest; **section 4 is the debt**: a manifest that claims a separation it does not
have costs the next extractor a day of confusion.

---

## The one file classification convention

Every script, role doc and process file carries a one-line marker in its own comment syntax — **with
the carve-outs at the end of this section, which are the files that cannot**:

```
# KIT-CLASS: KIT|MIXED|PROJECT — <one-line reason>. See process/EXTRACTION.md.
<!-- KIT-CLASS: … -->     (markdown)
```

`KIT` = travels unedited · `MIXED` = travels, but carries project law you must edit ·
`PROJECT` = does not travel. **This marker is the first entry in § The register of VALUE-KIND
markers below, and its model** — a new marker of that family registers there in the same change. **Classify a file by opening it**; this manifest can drift, the
marker in the file cannot be missed. **Where a file carries no marker, the carve-outs at the end of
this section say where its class lives instead** — opening those files will not answer, and each
absence is a derivation from something about the file rather than an omission.

**The `KIT` in `KIT-CLASS:` is this convention's own word — it is NOT the identifier prefix, and it
does not change when a project picks its prefix.** It only looks like the prefix because the shipped
placeholder prefix is also `KIT`: a prefix substitution that matched the key would leave
`<!-- XYZ-CLASS: KIT — … -->` in every marked file and every card minted from one, a line that refutes
itself. A tool that rewrites the
prefix therefore exempts this key by name, and any census of surviving placeholders exempts it in
the same change, or protecting the marker simply moves the failure into the census.

**And an instruction must not live inside a marker on a file whose marker will be removed.** The
marker is the *travel classification*; on a file that becomes the project's, graduation strips it.
Anything a reader still needs at that moment — a *replace me* notice, a *fill this in* notice —
belongs in the body, where removing the classification cannot remove it.

**Carve-outs to the marker itself, each a derivation rather than a preference**, the class-as-data
case below them included; *the list is the list.*

- **A vendored third-party directory inside a module carries no in-file class; it travels and is deletable with its module.** The directory holds third-party code and data under its own licence (the kit's only non-MIT shipped code is a module's Apache-2.0 vendor directory); its `LICENSE` is that text, its `NOTICE` lists every change (it records licence and changes, not a class), and the files keep their upstream headers and carry no `KIT-CLASS:` marker (an upstream re-copy would erase one).
- **Vendored skill directories are classified by the `Class` column of
  `.claude/skills/README.md`'s provenance table, not in-file.** *Why:* updating a skill from upstream is a **re-fetch and copy the folder over**, which
  **erases an in-file marker** — so a marker there would be a classification that silently disappears
  on the one operation the skill set is designed for, and its absence would read as an unclassified
  file rather than as an update. The provenance table survives the copy because it lives outside the
  directory being replaced. *Derive what is marked:* `grep -rl 'KIT-CLASS' .claude/skills/`.
- **The self-test's name lists carry no marker.** `scripts/test/CASE-LIST`, a module's `test/CASE-LIST`
  and `scripts/test/full-case-names.tsv` are data the harness reads a name at a time, and they travel with it.
- **`process/KIT-VERSION` carries no marker.** *Why:* it is a single version literal and **has no
  comment syntax** — any marker would become part of the value the release ritual reads. The same
  constraint applies to any file whose entire content is consumed as data.
- **A file BORN in your tree that will never travel carries no marker — and says so in one visible
  line of its own body.** *Why:* the marker is a **travel** classification, and a file that was never
  the kit's has no travel to classify; a `PROJECT` marker on it would answer a question nobody asked.
  **The visible line is not optional, and it is why this carve-out is written rather than left
  implied:** a bare absence is indistinguishable from an oversight, so without it the next extractor
  cannot tell deliberate non-marking from a file somebody forgot. *One sentence — "this file carries
  no `KIT-CLASS:` marker deliberately: it was born here and never travels" — discharges it.*
  **The distinction that decides this is whether the file's SHAPE travels, not whose content is in
  it:** `requirements/CORPUS.md` keeps its marker because the *shape* is the kit's however
  project-specific its entries become, while a feedback log you invent for your own use never had
  one.

**And the settings examples carry their class as data because JSON cannot carry a comment:**
each settings example (`.claude/settings.json.example`, `.claude/settings.unattended.json.example`) is JSON, so its classification is the `_KIT_CLASS` key beside its
other underscore-prefixed notes. *A convention that cannot be expressed in a file's own syntax is
expressed in that file's own terms, not abandoned.*

**A carve-out to the FLOOR, stated here because this is where the rule lives.** The kit's core assumes **git and
bash 3.2 or later** — and `scripts/hygiene/` is **Python 3, standard library only**. Those files are
**advisory instruments, never a gate**: they run only by hand, no gate calls them, no consumer inherits
them, and **a project that forbids Python deletes the directory and loses only the measurements** —
[`hygiene-checklist.md`](hygiene-checklist.md) states every shape in prose, so each one is
re-implementable in whatever the project already runs. Say so in the adapter if your project forbids
Python, the same way the shipped skill set handles its one optional Node dependency
(`.claude/skills/README.md`). *The floor is a claim about what the kit REQUIRES, not about what it
contains; an instrument you can delete is not a requirement.*
**A module is the other carve-out, and the general one.** Anything that needs more than the floor ships as a
module ([`MODULES.md`](MODULES.md)): stored disarmed, enabled per project, and free to be as stack-specific as its
job needs. The core does not name one.

**In this seed almost everything is `KIT`, and that is a fact about the seed, not a boast.** The
seed *is* the kit: it holds no product. `MIXED` here means *"the frame travels, the contents are
yours"* — the gate runner, the attribution hook, the release script, the self-test harness. As soon
as you fill in `PROJECT.md` and `AGENTS.md`, **those two are `PROJECT`-class by nature**: they are
the only files in the tree that never travel anywhere. **They LOSE their markers at that moment
rather than gaining `PROJECT` ones**, which is § The marker and graduation's act and is specified
there. Re-mark honestly as your own files accrete. A marker that says `KIT` over a file carrying your
product's law is worse than no marker.


## The register of VALUE-KIND markers — what a value IS, recorded beside it

**`KIT-CLASS:` above is one instance of a general move**, and this register is where the others are
listed. A **value-kind marker** answers a question no amount of reading the value itself will answer:
*what kind of thing is this, and therefore who owns it and what may be derived from it?*

<!-- VALUE-KIND-MARKERS:BEGIN — the register. A marker in use and absent from this table is the
     defect this register exists to make findable; the markers delimit it so that a check CAN derive
     the registered set without parsing prose. Anchored on the MARKERS, never on the wording around
     them — prose is not an anchor, and a derivation that keys on a sentence goes empty when the
     sentence is reworded. Move them if the block moves; never delete one without the other.

     NO SHIPPED PROGRAM READS THIS BLOCK, and that is stated here rather than left to be
     discovered. EVERY OTHER MARKER PAIR THIS KIT SHIPS IS READ by the self-test —
     contracts/README.md's EXEMPT-CLASSES, issue-creation.md's CLI-SHAPE-EXEMPT-CLASSES, the
     RULE-COPIES blocks, and ROLE-EXAMPLE-LABEL-TOKEN in THIS FILE a few sections down — so a reader meeting delimiters
     here reasonably infers a reader that does not exist, and the nearest counter-example to
     that inference is in the same document. Derive the set rather than trusting this sentence:
     `grep -rhoE '[A-Z][A-Z0-9-]*:BEGIN' . | sort -u`, then ask which names appear in a
     shipped program. The delimiters are worth keeping WITHOUT one: they make the register derivable by
     anyone who wants the set, and they hold the block's boundary against a reword. What they do not do is enforce the obligation stated below
     the table, which remains a discipline a person keeps.
     THE SECOND DIRECTION IS ALSO UNCHECKED: nothing asserts that a marker in USE appears in this
     table, which is the defect the register exists to make findable and is exactly what a reader
     would do first. Deriving markers in use needs a definition of "a marker" that survives
     contact with prose ABOUT markers — this document is full of it — and no cheap one has been
     found. That is the reason this is unread, and it is a reason rather than an oversight. -->

| Marker | What kind of value it marks | Authored in | Exceptions live |
|---|---|---|---|
| `KIT-CLASS:` | Whether a FILE travels — `KIT` / `MIXED` / `PROJECT` | § The one file classification convention, above | in that section's carve-outs |
| `KIT-DISPOSITION:` | What must HAPPEN to a file before day one is done — one of the disposition rows | § The second axis: DISPOSITION, below | in that section's own text |

<!-- VALUE-KIND-MARKERS:END -->

`KIT-MODULES:<slot>` lines are outside this register on purpose: they mark a position in a file, not what a value is.

**THE OBLIGATION, and it is the whole of the convention: a new marker is added to this table in the
same change that mints it.** One marker at a time, each earning its place from a real defect — this
is deliberately not a schema, and a marker invented before something needed it would be a vocabulary
nobody speaks.

**Why an index:** with nowhere to list a second marker beside the first, each new question of the same
shape gets a bespoke seam, its reasoning left in prose the next file starts over from.

**What this register does NOT claim.** It does not say a marker is the right answer to every question
about a value — the measured alternative is a **derivation** (a shape test plus an exemption list in
the sheet that owns the rule, as the shipped CLI-shape guard does), and where that works it is
better, because it needs nothing written on the value at all. **A marker earns its place only where
the distinction it carries cannot be derived from the value's shape or its path** — where two values
of different kinds sit at the same path, in the same table, on adjacent lines.

**And it cannot check that a marker's value is TRUE.** A register proves a marker was declared and
listed; whether the class it names is correct is the same limit `KIT-CLASS:` has always had, which is
why *classify a file by opening it* stands above.

## The second axis: DISPOSITION — what state must this file be in before day one is done?

`KIT-CLASS:` answers *does this travel to the next project?* It does not answer *what has to happen
to this file before this project is set up*, and the two have different readers: the classification
is read by whoever extracts the kit **out** of a project, the disposition by whoever is standing in
a fresh unpack with a day of work ahead of them.

**This is a second axis, not a second classification.** The convention above is still the one
classification convention; nothing here changes a `KIT-CLASS:` value, and a file has both a class
and a disposition at the same time.

| Disposition | Meaning | Members in this seed |
|---|---|---|
| **KEEP** | Travels unedited; stays visibly the kit's. **Some surfaces inside `process/**` are declared blanks and are named here rather than counted:** the *your project's instance* section that MOST doctrine sheets carry (not all — a sheet that is pure pattern has none, and **says so in its own header, which is the signal to read**: `grep -LiE '^<!-- KIT-CLASS:.*(fill-in|instance)' process/doctrine/*.md` — the header is where each sheet declares its split, so ask the header, not the prose), this manifest's § 4 debt list, the hygiene checklist's evidence column, and everything under `process/templates/`, which is hand-filled shapes throughout (see its own row below). *They are still `KEEP`, because what travels unedited is the SHEET — a bounded blank inside it is where the project's own text goes, not an edit to the kit's half. Read "travels unedited" without this and a reader leaves every one of them empty.* | `process/**`, `.claude/skills/**` |
| **STAMP** | *Retired.* The initializer once rewrote values into kit files, and every later upgrade of them was a hand merge. It now fills only FILL files, so no file carries this class. | — (the role documents and templates keep `<PREFIX>-NNN` and `<trunk>`; the project's values are in `scripts/config.sh`, which is FILL, and `process/ROLES`) |
| **FILL** | Ships as a shape with blanks. **Not done until no blank remains.** | `PROJECT.md`, `.env.example`, `.gitignore`'s build section, `scripts/verify.sh`'s `GATES`, `scripts/release.sh`'s config block, `setup.sh`'s runtime half, `scripts/config.sh`'s `CODE_GLOBS`/`TEST_GLOBS` — **the initializer never stamps these two**, the same FILL shape as `GATES`, not done until filled or declared deliberately empty — and `process/MODELS.md`'s ladder rows |
| **REPLACE** | Ships as **scaffolding to be thrown away and rewritten** — never edited into shape. | `AGENTS.md`, `README.md` |
| **SEED** | Ships empty or skeletal; accumulates this project's own content. | `progress.md`, `ARCHIVE.md`, `progress/**`, `requirements/CORPUS.md`, `requirements/DECISIONS.md`, `dev/**`, `process/ROLES` |
| **DELETE-IF-UNUSED** | Ships as an option. An unused option reads as a promise. | `modules/` (or, for each module the project will not enable, its directory or its pack), `install-kit.sh` once the kit is in place, and the refactor route: the Refactorer with the files that exist only to serve it (`scripts/new-refactor.sh`, `.claude/roles/refactorer.md`, `.claude/agents/refactorer-worker.md`, `.claude/templates/REFACTOR.template.md`). A project removes the modules it will not enable, and the refactor route if it never restructures; one that keeps either says so. The consumer machinery and the release ritual are options too, but they ship as the `consumers` and `release` packs and carry no marker: unpacking one is the decision to use it. The Refactorer's skills (`refactor-audit`, `refactor-planning`, `safety-net-check`, `migration-planning`) and its records folder, dev/refactor/, serve it too; they carry no marker, so no check asks about them, and a project removing the role decides them by hand |

*(The members are a **derivation of this seed**, not a definition of the axis. **A shipped file no
row names is `KEEP`.** A project that adds a surface gives it a disposition then.)*

### The `KIT-DISPOSITION:` marker — the table above says WHICH files, the marker says so ON them

The table is the axis's declaring site and stays that. **But a table of member lists is read by a
human and by nothing else**, so a file may also **declare its own disposition**, in the same comment
block as its `KIT-CLASS:` marker:

```
# KIT-CLASS: MIXED — <why it travels>
# KIT-DISPOSITION: FILL — <what the project fills, worded to stay true once it is filled>
```

**The form is constrained by shipped mechanisms, and each one decided a part of it:**

- **It sits in the SAME comment block as `KIT-CLASS:`**, never in a block of its own. `kit_rehead_card`
  (`scripts/lib/card-head.sh`) strips the `KIT-CLASS:` comment block when it mints a live card and
  **asserts the marker is gone afterwards**; a disposition in a separate block would survive into live
  cards, where it has no meaning — a minted card is nobody's day-one obligation. Sharing the block
  means the strip takes both, which is the behaviour we want and is already tested.
- **No initializer rewrite reaches it.** `kit-init.sh` writes no kit file. The one rewrite of kit
  files left is `scripts/lib/unstamp.sh`'s, which an upgrade runs to reverse the values an older
  initializer wrote: it hides every marker key on its one list behind a sentinel before it
  substitutes, so a later marker key joins that list once.
- **It is stripped at graduation with everything else in the block** where the file becomes `PROJECT`; a `MIXED`
  file keeps its block (§ The marker and graduation), so a `FILL` line's words say what stays true once it is filled. That is why **a REPLACE
  file's replace-me instruction still does not live here.** § The marker and graduation states the
  rule: an instruction must not live inside a marker on a file whose marker will be removed. A
  `FILL` disposition may live in the marker, because filling is discharged before graduation; a
  `REPLACE` disposition is *declared* in the marker but its **instruction** stays in the body; the
  `BOOTSTRAP-SCAFFOLDING` line is the sentinel the reader keys on for that row.

**What is marked so far, and what is not.** The `FILL`, `REPLACE` and `DELETE-IF-UNUSED` members are
declared — except `scripts/release.sh`'s config block, a block inside a travelling script whose
refusal to run until it is filled is its declaration (a project that unpacks the script fills the block;
one that leaves it packed has none) — because those are the three rows the one
shipped reader, `scripts/check-board.sh` arm `[g]`, measures. `scripts/config.sh` declares `FILL`
for the whole file, and `[g]` reads its `CODE_GLOBS` and `TEST_GLOBS` within it. **For REPLACE and DELETE-IF-UNUSED the
marker DISCOVERS; for FILL it only FILTERS:** arm `[g]` checks every tracked file that declares
REPLACE or DELETE-IF-UNUSED in its header block (the derivation below, the same for both), but
reads FILL **by name**: `PROJECT.md`'s blanks and its `principal:` line, the `FILL ME.` sentinel in
`.gitignore` and `.env.example`, and `scripts/config.sh`'s two glob arrays. `scripts/verify.sh` and
`setup.sh` declare FILL and nothing reads them, so a blank left there is not checked. `process/MODELS.md`
declares FILL and arm `[s]`, not `[g]`, counts its blank rows, as a report. **`KEEP`, `STAMP`
and `SEED` members are unmarked**, and an unmarked file is **not** a file with no disposition — it
is a file whose disposition is only in the table above. Derive what carries one rather than
assuming the set — **and anchor the derivation on the file's own header block, because this sheet
and the release notes both quote the marker as a worked example and a bare grep counts those as
declarations:**

```
for f in $(git grep -lE '^[[:space:]]*(#|<!--|//|--)?[[:space:]]*KIT-DISPOSITION:'); do
  head -12 "$f" | grep -qE '^[[:space:]]*(#|<!--|//|--)?[[:space:]]*KIT-DISPOSITION:' && echo "$f"
done
```

*The unanchored `grep -rl` answers "does anything mention this marker", not "which files declare
it": it also returns files that only quote the marker.*

**An absent marker therefore means "not yet declared", never "nothing to do"** — and a reader of
this marker must say which rows it measures, exactly as arm `[g]` does, rather than reporting silence
as a pass.

**REPLACE is the row that exists because of a measured failure**, and it is the one worth reading
twice. `README.md` has always carried a *replace me* notice; nothing named the class, nothing else
was in it, and nothing checked it. The failure that follows is not that an adopter ignores the
notice — it is that **scaffolding written well enough to be plausible gets edited instead of
replaced.** A generically-filled adapter arrives with a filled roles table, a filled prefix table
and real house rules, so the reader fills two angle brackets and moves on, and the project carries
the kit's generic law forever. **A REPLACE file is therefore shipped deliberately unusable as-is** —
it states that it is scaffolding in its own first lines — because a REPLACE file that could be
mistaken for a finished one will be.

**What discharges each row is different, and saying so is the point of having the axis:**

- **KEEP** — nothing. Leaving it alone is the correct action, and an edit to a KEEP file is drift
  the next extraction pays for.
- **STAMP** — retired: no file is rewritten by the initializer any more (the class stays in this table so a project stamped by an
  older kit can read what it was).
- **FILL** — a human or an agent, by hand, reading the blank's own instruction. **A blank left in a
  FILL file is not a cosmetic debt:** `verify.sh`'s `GATES` ships empty, so an unfilled one is a
  gate runner with nothing to run, and the first landing sets the precedent that landings are
  ungated.
- **REPLACE** — deletion and rewriting, not editing.
- **SEED** — the project, over time. **A SEED file is never "done"**, which is exactly why it must
  not be judged by the same test as FILL: emptiness is its correct day-one state.
- **DELETE-IF-UNUSED** — a decision, recorded either way. Removing it and *keeping it on purpose*
  are both discharges; **leaving it undecided is not**, because the next reader cannot tell an
  option that was weighed from one nobody opened. The kept-on-purpose half is recorded in the
  exact mechanical form [`SEED.md`](SEED.md) step 8 states, and arm `[g]` reads that form, never a
  mention of the member by basename or in free prose.

### The marker and graduation — strip where the class becomes `PROJECT`

A file that becomes the project's own stops being classified for travel, and its marker goes with
it. The rule is the one already stated above, applied at the moment it bites: **strip the
`KIT-CLASS:` marker where the file's class has become `PROJECT`; keep it — and re-mark it honestly
— where the file stays `KIT` or `MIXED`.**

**Read the rule off the class, never off the disposition.** `scripts/verify.sh` is FILL and
`setup.sh` is FILL, and both keep their markers, because both are `MIXED`: the frame travels and
only the contents are yours. A strip rule phrased over the disposition instead — *"strip on REPLACE
and FILL"* — contradicts itself on exactly those two files.

And the constraint that follows from stripping, which is easy to violate months earlier than it is
noticed: **an instruction must not live inside a marker on a file whose marker will be removed.** A
*replace me* notice belongs in the body, where removing the classification cannot remove the
instruction. *(Stated above under the classification convention; repeated here because this is the
section where somebody is deciding what to strip.)*

**The test is whether the instruction still has work to do at the moment the marker comes off**, and
that admits one case people keep re-deriving, so it is written here once:

- **A fill-in instruction MAY live inside a marker**, because it is **discharged before graduation**.
  `PROJECT.md`'s marker says *fill every `<angle-bracket>`*; you fill them on day one, and only then
  does the file become `PROJECT`-class and lose its marker. At the moment of stripping there is no
  reader left who needs the instruction — it has already been obeyed.
- **A replace-me instruction MAY NOT**, because it is **the very act graduation performs**. It is
  still in force at the moment the marker would be removed, so a marker-borne copy is removed by the
  operation it was there to prompt. That is why `README.md` and the `AGENTS.md` stub carry their
  notices in the body.

*So the rule is about the instruction's lifetime, not about where instructions look tidy.* A marker
may carry an instruction that dies before it does.

### Day one is done when every row is discharged

That covers the file-state bullets of [`SEED.md`](SEED.md) § Day one is done when, said in terms of
the axis rather than as a list of filenames; the PRD, first-card and feedback items are SEED's alone.
The axis is what makes it enumerable instead of remembered. **Until then the repository is a kit wearing a project's name**, which is the state
this axis exists to make visible and finite.

## The one rule about counting

**A census number written in prose is exactly the kind of claim that rots,** and this manifest's entire job is to be true when read.

**So this manifest carries no census numbers.** Run the command; its output is the only digit that
is ever correct:

```bash
git grep -l "KIT-CLASS:" | wc -l                                      # every classified file, plus any that quote the marker
find scripts -type f | wc -l                                          # scripts/
find .claude/roles -type f | wc -l                                    # role docs
find process -type f | wc -l                                          # process/ itself
find process/doctrine -type f | wc -l                                 # doctrine sheets
find process/contracts -type f | wc -l                                # contract sheets + the index
find process/templates -type f | wc -l                                # templates
```

The rule generalizes past this file, and it is doctrine:
[`doctrine/staleness.md`](doctrine/staleness.md) § C — **derive, date, or do not state.** Where a
number appears anywhere below, it is either the direct output of a command stated beside it, or it
names the guard whose job is to keep it honest.

---

## 1. COPY — take these as they are

| Path | What it is |
|---|---|
| `LICENSE` | MIT — covers the kit's own mechanism (`scripts/`, `process/`, `.claude/`). Travels unedited; see its own text for why MIT specifically (the vendored Dev skill set). |
| `LICENSE-CONTENT` | CC0-1.0 — covers the scaffold content you copy, edit and eventually delete (templates, the bootstrap files). Travels unedited. |
| `LICENSE-THIRD-PARTY` | Apache-2.0 — the licence and notice of code a module vendors, kept in core because that module ships packed. Travels unedited; no in-file class, as `LICENSE`. |
| `.gitattributes` | Pins every program the kit ships to LF line endings, so a checkout with `core.autocrlf=true` still runs them. `KIT`. Adopt unedited. |
| `docs/README.md` | The `docs/` directory's purpose statement — reference material the project did not write. Travels unedited; **everything else you put in there is yours.** |
| `dev/` | The working-records tree. Its index (`dev/README.md`) carries a discipline that travels and rows that are yours — every file you add there gets one; the folder READMEs travel unedited; `dev/downtime-queue.md` is `MIXED` — the queue's shape travels, every row is yours. Everything you add there is yours. |
| `process/MANUAL.md` | The transferable operating manual. Adopt unedited. |
| `process/SEED.md` | The you-have-nothing front door. Adopt unedited; it names no project. |
| `process/GIT-HOSTING.md` | Local-only, bare-repo and hosted-forge options. The kit assumes **git**, not a forge. |
| `process/UPGRADE-SEAT.md` | The brief an owner hands to one dispatched seat to apply a newer kit: authority recorded once, staged in a worktree and landed on the trunk by `register-commit.sh`, checklist, self-test, the project's own gates, finish, handoff. Adopt unedited; it names no project. |
| `process/ROLES` | The roles this project adds to its role set, one line each; ships with no role line. `MIXED`, `SEED`: the shape is the kit's, the lines are yours (§ 2.4). Adopt as shipped and add lines. |
| `process/MODELS.md` | The model ladder: one `(model, effort)` row per work class, which `scripts/set-models.sh` fills and `check-board.sh` arm `[s]` reads; ships with every cell `<fill in>`. `MIXED`, `FILL`: the shape is the kit's, the rows are yours, so the upgrade never replaces it once filled; the contract and its riders are `.claude/roles/orchestrator.md` § Model & effort contract. |
| `process/READING.tsv` | What each way of starting a session reads before its first edit, and the bar each is held to; `scripts/test/cases/reading.sh` (in the `selftest` pack) derives the set from the text and fails above a bar. `KIT`. Adopt unedited; it describes the kit's own text, and the case is N/A once the project owns its adapter. |
| `process/MODULES.md` | What an optional module is, how to enable and disable one, each extension point it can use, and how to write one. Adopt unedited; it names no project. |
| `process/KIT-RELEASE-NOTES.md` | The adopter-facing notes: its own headings are its contents. Adopt unedited; `scripts/kit-upgrade.sh` reads it. |
| `process/KIT-VERSION` | The one version literal of the kit you adopted, and nothing else. Adopt unedited; it is what an upgrade compares against. |
| `process/KIT-MANIFEST` | Generated when the zip is built (`scripts/kit-manifest.sh` writes it in a clone, § 1.1), never tracked in the kit's own source: one row per shipped file (hash, path, `KIT-CLASS`, `KIT-DISPOSITION` — `-` where a file declares none). Adopt unedited; the initializer, the upgrade script and the self-test read it. The disposition column is how the self-test knows a missing `DELETE-IF-UNUSED` member was removed on purpose: the declaration leaves with the file, the manifest keeps it. |
| `process/KIT-RELEASE-HISTORY.md` | The Action required entries of the releases older than the newest, written at each cut. `scripts/kit-upgrade.sh` reads it with `KIT-RELEASE-NOTES.md`. Adopt unedited. |
| `process/doctrine/` | Process doctrine. **Every sheet states its own pattern/instance split at the top; obey it** — § A (or the sections it names) travels, and the instance section is a **blank you fill**, not an example to keep. `find process/doctrine -type f` lists them, bar those in the `rituals` pack until it is unpacked; the doctrine table in `MANUAL.md` is the index, and a new sheet joins that table **in the same change** that creates it. |
| `process/contracts/` | **The gate contracts — one sheet per gate plus an index.** Per gate: purpose, hard invariants, refusal conditions, what green means, minimal interface, and a pointer to *one* implementation. **This is the route for an adopter who takes NONE of the scripts:** you still owe every invariant in these sheets. Adopt unedited — **a sheet's § 6 is where its implementation pointer belongs, and a citation earlier is a defect to fix rather than a licence to add more.** **Two carve-outs, both deliberate and both outside § 6:** `issue-creation.md` § 3 fixes the meaning of `--dry-run` and `--apply` kit-wide, because that is a rule about the vocabulary every tool shares rather than a description of one implementation; and `config-seam.md` § 2 fixes the POSIX-shell declaration shapes (`NAME="${NAME:-value}"` / `NAME='value'`) — a seam anything must parse textually has to name the syntax it parses. Some sheets describe no script at all, and each says so in its own § 6. A sheet without a shipped implementation is not an omission: the rule still travels. |
| `process/templates/` | Fill-in-the-blank shapes — including `KIT-FEEDBACK.skeleton.md`, the one document that flows OUTWARD, sent only when the project chooses (`doctrine/distribution.md` § A.8): copy it to `process/KIT-FEEDBACK.md` on day one, empty rather than fabricated, and write its About block by hand. **Hand-filled** — the initializer fills none of them, so they carry no prefix literal. Blanks are `<angle brackets>`. **A FILL file has no template here: it ships as its own blank instance and is filled in place.** *A template nothing stamps drifts from the instance it claims to be — every edit reaches the live sheet and none reaches the copy, and nothing in the tree compares them.* The round templates are in the `rituals` pack. |
| `process/hygiene-checklist.md` | The shapes a hygiene pass looks for, plus two ratchet rules and the anti-pigeonhole reservation. **The cadence is advisory; the pre-cut sweep is MANDATORY when the slate came from a round.** The shapes travel with their **evidence columns blank**. |
| `process/EXTRACTION.md` | This file. Update its § 4 as you pay the debts down, and **add the debts you discover** — that is ratchet rule 1 applied to a manifest. |
| `.claude/roles/` | The role docs. Read each one's marker rather than assuming a split: `grep -l 'KIT-CLASS: MIXED' .claude/roles/*.md` returns nothing in this seed, and § 4.2 says why the pull toward `MIXED` was real anyway. |
| `.claude/skills/` | The named practices, one directory each, plus an index. |
| `.claude/agents/` | Leaf-worker agent definitions — **this is where the model/effort ladder's defaults physically live** ([`doctrine/model-provisioning.md`](doctrine/model-provisioning.md) § B.1). |
| `.claude/workflows/` | The serial and paired multi-issue runners. |
| `.claude/templates/` | **COPY — and every file in it is marked `KIT-CLASS: KIT`, which is the authority.** The item templates travel whole; `kit-init.sh` leaves them byte-identical (they say `<PREFIX>-NNN` and `<trunk>`), and `kit-upgrade.sh` puts back a copy an older initializer stamped. |
| **The kanban script set** — § 1.1 | The executable half of the kit. |
| `setup.sh` | **MIXED**: the frame is the kit's, the language runtime is yours. See § 1.1. |
| `install-kit.sh` | **KIT, `DELETE-IF-UNUSED`.** The unpack aid: copies the kit into a project folder by `process/KIT-MANIFEST`'s rows, dotfiles included, never overwriting, and checks the copy. Delete it once the kit is in place. |
| `modules/` | **Optional overlays, shipped DISARMED and off.** One directory per module (`module.manifest`, its files, a `SETUP.md` and an optional `setup.sh`, an optional `RELEASE-NOTES.md`, its own self-test cases under `test/`); a harness-facing name is stored as the core stores it (`_claude/`), so nothing here is read by a harness. A file that is copied into a shared file or minted into a card carries no `KIT-CLASS:` marker, since it would be copied with it; its class is the module's. `scripts/module.sh enable <name>` places a module and records it, with the sha256 of each file, in `process/MODULES` — **a state file `module.sh` writes and the zip never ships, `MIXED`**, so an upgrade has no copy of it to replace. Delete a module's directory, or `modules/`, to decline it; [`MODULES.md`](MODULES.md) is the guide and [`contracts/module-lifecycle.md`](contracts/module-lifecycle.md) the contract. |
| `packs/` | **Shipped files that leave the default unpack, packed.** One `.kitpack` per pack (a git bundle; `process/MODULES.md` § Packs), plus a `.gitattributes` that stops a root attribute rule rewriting a pack's bytes. Whatever the zip ships here is KIT and is read by `scripts/lib/kitpack.sh`; an adopter never edits a pack. |
| `consumers/` | **OPTIONAL, and shipped packed** (the `consumers` pack). The thin machinery for the case where something else vendors your project, governed by [`doctrine/distribution.md`](doctrine/distribution.md). **Unpack it (`./scripts/pack.sh unpack consumers`) only if your project ships to someone**: a pack is read by nothing until it is unpacked, so an unused one promises nothing. |

**THE MODEL PINS ARE PRODUCT NAMES, AND THIS IS WHERE THEY ARE DECLARED.** Every leaf-worker
definition under `.claude/agents/` carries a `model:` in its frontmatter, and those values are a
**vendor's product names** — the one class of fact § 4.10 otherwise keeps out of the kit. They are
kept rather than emptied, because the orchestrator role doc calls them *"a starting
position"* and a plain spawn being correctly provisioned with no action is load-bearing.

**A CARVE-OUT FROM § 4.10, NAMED HERE RATHER THAN LEFT AS AN EXCEPTION NOBODY WROTE DOWN**, in the
same shape and for the same reason as the skills provenance table's `Class` column: the declaration
lives **outside the directory it describes**, so a re-copy of `.claude/agents/` cannot erase it.

Every shipped definition is pinned at the higher tier, the seed default the orchestrator's § Model & effort
contract promises.

**THE VALUES ARE NOT WRITTEN HERE, DELIBERATELY** — derive them:
`for f in .claude/agents/*.md; do grep -m1 '^model:' "$f"; done`. Writing them here would be a second
copy of a vendor's product names, going stale on the vendor's schedule rather than ours, in the very
document that exists to say the copy is a debt.

**THE DEBT, STATED:** these pins go stale when the vendor renames or retires a tier, and **nothing in
the kit detects that** — no gate reads them and no reachability check can know what a model name
means. An adopter re-provisioning is the intended cure, and `process/MODELS.md` is
where they record what they chose.


**`.claude/settings.json.example` is COPY** — nothing inside it is yours to fill in; what it asks is whether to activate the hooks at all, which execute shell. § 2.8.

### 1.1 The kanban script set

Every category below is named **exhaustively**, so counting its own list is the census — no
subtotal is stated separately (§ The one rule about counting).

**Bootstrap (KIT):** `kit-init.sh` — **the executable initializer; run it first.** It fills the
project's values into the files that are the project's, creates the board, wires the git hooks path, then **proves** the result with a self-check. § 1.3 is
written around it.

**Upgrade (KIT):** `kit-upgrade.sh` — run from a NEWER kit's unzipped copy against an adopted tree:
it takes what the project never changed, stages the rest behind a checklist, and stamps
`process/KIT-VERSION` only when the checklist is done. For an enabled module it does the same to the files the
module placed, by the sha256 `process/MODULES` records ([`MODULES.md`](MODULES.md)).

**Manifest (KIT):** `kit-manifest.sh` — writes `process/KIT-MANIFEST` in a clone of the kit, from the committed tree, with `lib/kit-manifest.sh`, the writer the release build calls too. A release zip carries the manifest; a clone does not. It refuses in a tree that has started (the probe `kit-init.sh` uses): a project upgrades from a release zip, and a manifest written over its files would list its own as the kit's.

**Modules (KIT):** `module.sh` — lists, enables and disables the optional modules under `modules/`; `lib/modules.sh` is its
manifest reader, planner and record (`process/MODULES`), and what `kit-upgrade.sh` calls for an enabled module;
`lib/pack-overlay.sh` builds the tree of module sources they read, a packed module read in place;
`kit-init.sh --with` enables one on day one. See [`MODULES.md`](MODULES.md).

**Packs (KIT):** `pack.sh` — lists, verifies, unpacks and removes the packs a project holds; `lib/kitpack.sh` is the format's one reader
and builder, which the release build calls too. See [`MODULES.md`](MODULES.md) § Packs and [`contracts/pack.md`](contracts/pack.md).

**Provisioning (KIT):** `set-models.sh` — writes a work class's `(model, effort)` pair to its
leaf-worker pin(s), the ladder row and, for the runner default, the workflow runners together, so
none of the places `doctrine/model-provisioning.md` § B.1 lists can disagree with another. It
keeps `.claude/model-pins.record` — what it last wrote to each pin — which `check-board.sh` arm `[s]` reads.

**Board + item lifecycle (KIT):** `config.sh` · `check-board.sh` · `move-issue.sh` ·
`finish-pr.sh` · `new-issue.sh` · `new-bug.sh` · `new-refactor.sh` · `new-prd.sh` · `next-id.sh` · `read-verdict.sh` ·
`subtask.sh` · `archive.sh` · `archive-progress.sh` · `register-commit.sh` — the ad hoc metadata
route: `move-issue.sh`'s kanban-worktree machinery, generalized from a board move to any
register/PRD/`dev/` path, for a caller sitting in a linked worktree on a branch of its own. `drift-ack.sh` is the one
writer of `progress/drift-acknowledged.tsv`, which `check-board.sh` reads (`process/contracts/drift-report.md` § 2).

**Machinery + hooks (KIT, MIXED where noted):** `lib/addon-check.sh` · `lib/agent-record.sh` · `lib/attrib-trailer.sh` · `lib/board-properties.sh` · `lib/branch-rev.sh` · `lib/card-field.sh` · `lib/card-head.sh` · `lib/config-lib.sh` · `lib/decision-register.sh` · `lib/drift-window.sh` · `lib/exit-trap.sh` · `lib/glob-array.sh` · `lib/hat-file.sh` · `lib/hold-output.sh` · `lib/hook-json.sh` · `lib/kanban-worktree.sh` · `lib/kit-manifest.sh` · `lib/kitpack.sh` · `lib/lived-probe.sh` · `lib/marker-block.sh` · `lib/model-pins.sh` · `lib/modules.sh` · `lib/mutants.sh` · `lib/pack-overlay.sh` · `lib/pm-field.sh` · `lib/progress-record.sh` · `lib/push-retry.sh` · `lib/qa-gate.sh` · `lib/refuse.sh` · `lib/role-set.sh` · `lib/status-folders.sh` · `lib/unstamp.sh` · `lib/usage.sh` ·
`hooks/agent-message.sh` (hands another agent's hook message to the three hooks after it) · `hooks/agent-record.sh` · `hooks/require-role.sh` · `hooks/session-start.sh` · `hooks/stop-ask.sh` (wired only in the
unattended launch profile — § 2.8) · `githooks/applypatch-msg` and `githooks/prepare-commit-msg` (each delegates to
`githooks/commit-msg`, which is MIXED — the table below — its role line being the base every
project's `process/ROLES` extends or narrows) · `githooks/pre-commit` (KIT — it reads the project's
`CODE_GLOBS` out of `scripts/config.sh` rather than carrying a project part of its own) · `githooks/post-commit` (KIT — it records which session made a commit, from the harness's own variables or the commit's process lineage, and never fails a commit) · `githooks/post-merge` (KIT — it hands a merge commit this repository made to `post-commit`, which git does not run for one)

**Extension points (KIT):** a directory the kit reads and a file added to it is the extension.
`scripts/check-board.d/` holds the `[+<name>]` arms of the drift report (it ships a README; the contract is
[`contracts/drift-report.md`](contracts/drift-report.md) § 5), `process/evidence-kinds.d/` holds extra QA
evidence kinds (`lib/qa-gate.sh`'s `kit_qa_evidence_kinds` reads it at the trunk; the kit ships no file in it,
so the directory appears with the first kind), `process/roles.d/` holds role layers (§ 2.4),
`scripts/move-check.d/<target>/` holds a board move's checks (`lib/addon-check.sh` runs them from the trunk;
[`contracts/board-mover.md`](contracts/board-mover.md) § 3), `scripts/qa-cell.d/<evidence kind>/` holds the
cell checks of a QA row of that kind (`lib/qa-gate.sh`; [`contracts/landing-gate.md`](contracts/landing-gate.md) § 3)
and `process/fragments.d/<template>/` holds what a new PRD or card is minted with (`lib/card-head.sh`;
[`contracts/issue-creation.md`](contracts/issue-creation.md) § 3). The kit ships no file in `move-check.d/`,
`qa-cell.d/` or `fragments.d/`, so each directory appears with its first file. The self-test loads an add-on's cases from
`modules/<name>/test/` (`scripts/test/lib/addon-cases.sh`;
[`contracts/self-test-harness.md`](contracts/self-test-harness.md) § 3).
`lib/marker-block.sh` writes a marked block before a `<!-- KIT-MODULES:<slot> -->` line, which `PROJECT.md` and
`requirements/CORPUS.md` carry, and `PRD.template.md` carries the `story-fields` slot line the mint removes: those lines are the kit's, so keep them.

**Liveness (KIT):** `stall.sh` — the ABSENCE half of the liveness ritual. It reads the
remote's freshest ref and **exits 3 on STALLED**, and takes `--quiet-minutes` and `--remote`.
It sits in its own category because this
section's own claim — *every category below is named exhaustively, so counting its own list is the
census* — is falsified by any file that belongs to none.

**Advisory instruments (KIT, never a gate):** everything under `scripts/hygiene/` — they read the
tree, print a report, and change nothing. Described by
[`hygiene-checklist.md`](hygiene-checklist.md).

**The non-blocking question (KIT):** `ask.sh` — writes one question file to the channel
`PROJECT.md`'s `principal:` section declares, so work records a question for a human who may not
be watching without waiting on the answer. § 2.10 describes it.

**Take but EDIT** — the files whose **project half you fill on day one**. It is **not** simply the
`MIXED` class — see the exclusion below the table.

| File | The kit half | Your half |
|---|---|---|
| `githooks/commit-msg` | write-time enforcement, closed set, instructive refusal — **and its second rule, the refusal of generated co-author trailers and *"Generated with"* lines, which is wholly the kit's**: nothing stamps its marker list and no project edits it | the **membership** of the role set, which you change without editing the file: the initializer writes no kit file, and your roles are lines in `process/ROLES` (§ 2.4), where `kit-init --roles` puts them — **and nothing else**. *The hook enforces two rules; only the first has a project-owned part. A reader who takes this row as describing the whole file will look for a project seam in the second rule and find none, which is the answer, not a gap.* |
| `verify.sh` | one runner, fixed order, one summary block, the narrowed mode and its unskippable floor | the **declared gate table** and the floor's membership |
| `release.sh` (the `release` pack) | preflight → bump → attributed commit → annotated tag → push → publish, and the refusals | which files carry the version, which documents are required, whether anything is published at all |
| `test/run.sh` and what it sources (`test/lib/`, `test/cases/`) | the throwaway sandbox with its own publication target, three-way accounting, capability probes, the test-only marker | any case family that pins **your** facts |
| `setup.sh` | the shape: environment → install → gate → hooks path | **everything about your language runtime** |
| `config.sh` | none in this file: what each knob means, and the functions that read them, are `lib/config-lib.sh`, which an upgrade replaces | the values; `CODE_GLOBS` and `TEST_GLOBS` ship empty and the initializer never fills them (§ 2.1); `check-board.sh` arm `[g]` reports them unfilled |
| `.env.example` | the kit's own entries, complete | the **project block** below them |
| `.gitignore` | the kit's own entries, complete | the marked **build-artifact section** |

**Two `MIXED` files are deliberately NOT rows here: `progress/history/INDEX.md` and
`dev/downtime-queue.md`.** Their project half is **accumulated, not filled** — rows arrive as the log
rotates or the queue grows — so it is `SEED`-shaped work rather than a day-one touch. The recipe
below also returns `process/MODELS.md` and `process/ROLES` (their rows are in § 1's table) and a module's own `MIXED` file, which
travels with its module.

**Derive the class rather than trusting this table, and anchor to the FIRST marker per file:**

```sh
for f in $(git grep -l 'KIT-CLASS:'); do
  grep -m1 -o 'KIT-CLASS: [A-Z-]*' "$f" | grep -q MIXED && echo "$f"
done
```

*The `-m1` is load-bearing and a plain `grep -rl 'KIT-CLASS: MIXED'` is wrong:* `scripts/kit-init.sh`
is `KIT`, and it **generates** a `verify.sh` — so it carries a `MIXED` marker for the file it writes,
inside a heredoc. **A generator that emits a classified file contains that file's marker**, and any
census that does not read the first marker per file counts the generator as its own output.

**Run `./scripts/test/run.sh` right after extraction.** Its own summary prints its
passed, failed, skipped and N/A-on-lived-tree counts (the last is expected only on an adopted tree);
their total must equal an independent count of its defined cases (after `./scripts/pack.sh unpack selftest`;
before it the run is the smoke list, and the line after its summary says how many cases are in a pack). The families
that pin an installation's own facts are the ones expected to redden first — that is the harness
working, not a broken extraction.

### 1.2 The board itself

`progress/` (the status folders + `history/`), `progress.md`, `ARCHIVE.md` and `requirements/`
are **shape, not content**. Copying another project's items is never right — but *"create them
empty"* is wrong in two ways an adopter only discovers by failure; § 1.3 states both.

**Copy the FORMAT, not the content.** Two `requirements/` documents are **format templates**, and
saying so is what stops them reading as *not part of the kit*:

| Path | What travels | What does not |
|---|---|---|
| `requirements/CORPUS.md` | The **shape**: a north-star statement, an enumerable manifest, a bucket classification for every root document and top-level directory, and a precedence clause. | Every entry. |
| `requirements/DECISIONS.md` | The **shape**: permanent ids that are retired rather than reused; each entry exactly *current ruling / one line of why / provenance*; the register as a **projection** of current state, with history in the ledger. | Every ruling. |

Both ship as their own blanks and are filled in place. So does `progress.md`;
[`templates/progress.skeleton.md`](templates/progress.skeleton.md) is its shape for a project that
reimplements `kit-init.sh`.

### 1.3 Day one — RUN THE INITIALIZER

```bash
./scripts/kit-init.sh --prefix XYZ --trunk main            # add --roles / --gate-command / --with <module> as needed
./scripts/kit-init.sh --help                               # every option and the remote precondition
                                                           # (the recipes print on refusal)
```

**Copy the files in § 1 first, then run this.** `kit-init.sh` is **configure-only** — it does not
copy the kit (there is no `--from` mode: the copy-list is authored here, and a second executable
copy of it would drift). Its preflight checks a **hand-listed minimum** of that copy-list — the
files without which nothing else can run — and refuses, naming each one that is missing. **It is
not a check against § 1's list**: a file an adopter deletes is theirs to delete, and a manifest-wide
presence check would refuse every legitimate deletion. A file that travels but is not in the minimum
is not caught here.

It performs every precondition in the table below, then **proves them** with a **self-check** that
mints a scratch item, moves it through two columns, asserts the drift report clean, and has a real
commit **rejected** by the attribution hook — the whole point being that *running finds what reading does not.*
The behaviours worth knowing before you run it — the refusal conditions are in
[`contracts/initializer.md`](contracts/initializer.md) § 3, and every refusal prints its own reason:

- **The trunk is confirmed, never inferred** ([`contracts/initializer.md`](contracts/initializer.md)
  §§ 2 and 3).
- **It guides the remote, it does not create one.** No remote / no published default branch /
  unborn HEAD ⇒ refusal **with [`GIT-HOSTING.md`](GIT-HOSTING.md) § 3's recipe**, whose step 1 is
  the local bare-repository recipe for an offline project. Creating a remote is a
  repository-topology decision an initializer must not make for you.
- **A filesystem remote must be an ABSOLUTE path; a relative one refuses, with the one-line fix**
  ([`contracts/initializer.md`](contracts/initializer.md) § 3). *Why:* the auxiliary checkout runs
  version-control operations from a different working directory, where a relative path resolves
  somewhere else or nowhere — so the failure surfaces later, in another tool, as a missing remote.
- **It runs a placeholder census on its own output and fails loudly on a non-zero result**
  ([`contracts/config-seam.md`](contracts/config-seam.md) § 4.3). *Not "refuses": the census runs
  after the initializing commit, so the tree is already written when it fires — it reports the bad
  result, it does not prevent it.* The promise *"the travelling files are clean"* is measured, not asserted.
- **A shipped path on disk but not committed refuses** — per the shipped `process/KIT-MANIFEST`,
  naming the command that commits the kit. The initializer commits only the paths it writes, so the
  rest would never reach the trunk.
- **A checkout that is not on the trunk, or holds uncommitted tracked changes, refuses; so does a
  value of the wrong shape, an empty `--gate-command`, and your own untracked files under a path
  the initializer commits** (it stages those paths whole, so they would be pushed with its commit).
- **A second run refuses.** It names what is already stamped and writes nothing — a half-stamped
  repository is the worst outcome available, so there is no resume path. The same rule protects any
  repository that has already lived.

**The manual sequence below is the FALLBACK**, and it is still the authoritative statement of
*what* must be true — read it if you are adopting into a stack that cannot run these scripts, or if
you want to know what the initializer is doing to your repository. **A non-shell adopter's route is
[`contracts/`](contracts/)**; the initializer's own contract is
[`contracts/initializer.md`](contracts/initializer.md).

| Precondition | Performed by | Why |
|---|---|---|
| **A remote exists and publishes a default branch** — `git remote add origin …`, push the trunk, then `git remote set-head origin <trunk>` (name the branch: asking the remote for its own HEAD fails against a freshly created bare repository). Do it **before** the first board move. | *guided, not automated* — the initializer's preflight refuses with [`GIT-HOSTING.md`](GIT-HOSTING.md) § 3's recipe, then **confirms the trunk** and prints it. | The trunk resolution is a fallback chain, and a chain that ends in a literal can only guess — it warns, but cannot know it is right. With no published default branch a fresh repository silently gets **somebody else's** trunk name, and you find out when the first board move pushes to a branch nobody meant. |
| **A keep-file in every `progress/` folder.** | **the initializer's board step** — it creates one per folder and then **asserts the count**, derived from the declared folder set, never a hand-typed digit. | Version control does not track an empty directory, so a fresh clone has no board folders — and the board mover **aborts** when its target container is missing. *"Create them empty"* does not survive a clone; a keep-file does. |
| **A `progress.md` skeleton** — a `## Log` heading, under which each session's entries sit beneath a dated `### YYYY-MM-DD [Role] <title>` boundary. | **the initializer's board step** (an existing `progress.md` without a `## Log` heading is an error, not a silent pass). It writes the archive-index stub with its exact heading in the same step. | The drift report probes for the heading before it can report the log's size; the log rotation splits the file on the dated boundaries. **One** skeleton, both consumers. |
| **A gate runner written before your FIRST merge** — not "eventually". | **`--gate-command "<cmd>"`** declares your gate: it **fills** the shipped frame's empty `GATES` table with `<cmd>` as the first record, or writes a minimal runner if no `scripts/verify.sh` exists. Without the flag an existing, executable gate runner is a **required** precondition and its absence refuses — but the shipped frame **refuses to run while its table is empty**, so omit the flag only after declaring your gates by hand. It never overwrites a declared table. | The landing gate **refuses to land** when the gate definition is missing, not executable, not tracked, or locally modified. A hard landing precondition, not a recommendation. |
| **The hooks path points at the kit's hooks**, and the auxiliary checkout plus the session-role file are ignored. | **the initializer's hook-wiring and ignore steps.** The self-check then **proves** the wiring by making a real prefix-less commit and requiring it to be **rejected**. | Without the wiring the role guard never fires and the audit trail erodes silently. Without the ignore entries every board move leaves the tree looking dirty — and versioned session state reaches a landing gate as a merge conflict over a fact nobody was collaborating on. |
| **The initialized tree is COMMITTED AND PUSHED to the trunk** before the first board move. | **the initializer's commit step.** | Every kanban operation runs inside the auxiliary checkout, which is reset to the published trunk on each operation. A board that exists only in your checkout is invisible to the board mover. |

---

## 2. CONFIGURE — the seams, with their real knobs

### 2.1 `scripts/config.sh` holds the values; `scripts/lib/config-lib.sh` says what each knob means

| Knob | What it controls |
|---|---|
| `ISSUE_PREFIX` | The prefix in item filenames and headers — `${ISSUE_PREFIX}-001-<slug>.md`. Used by every creating script and by the archive sweep. **Changing it takes effect on the next invocation; existing files are NOT renamed** — history keeps the identifiers it was born with. |
| `PRD_PREFIX` | The spec prefix. The default is fine for most projects. |
| `PROJECT_NAME` | The project's own name, filled by `kit-init.sh` alongside the issue prefix. |
| `validate_issue_id()` | The shared read-only guard: requires an id, enforces the declared shape, hard-errors on an id already live, and **warns** when the id appears only in the archive. Creating scripts are deliberately **stateless** — the caller supplies the number, and `next-id.sh` suggests it. |
| `CODE_GLOBS` | The code-vs-metadata boundary (§ 2.6), read by `scripts/githooks/pre-commit`. **Ships empty; `kit-init.sh` never touches it.** What empty means and how to declare it empty on purpose are its entry in `scripts/lib/config-lib.sh`. |
| `TEST_GLOBS` | The test-path definition the ablation-record rule needs, read by `scripts/finish-pr.sh`. **Ships empty; `kit-init.sh` never touches it.** Its convention is its entry in `scripts/lib/config-lib.sh`. |
| `POST_MERGE_PREP` | An optional command that prepares each fresh worktree a gate runs in: `scripts/finish-pr.sh` before and after the merge, the move to `qa_complete/` (`scripts/lib/qa-gate.sh`), and the export mutants run in (`scripts/lib/mutants.sh`). Declared in `config.sh`, explained in `scripts/lib/config-lib.sh`; what the landing does with it is [`contracts/landing-gate.md`](contracts/landing-gate.md) § 4. |
| `MUTANT_CMD` | Optional, and not in the shipped file: the command that runs QA's mutants. Its home is `dev/evidence/README.md` § Mutants. |
| The publication remote *(not a `config.sh` knob: `KWT_REMOTE`, in `scripts/lib/kanban-worktree.sh`)* | Every fetch / push / remote-ref operation in the auxiliary checkout goes through it. Override for a fork or mirror workflow with a one-off environment value. |
| The **trunk** | *not a variable* — **a resolution chain** in `scripts/lib/kanban-worktree.sh`: `<remote>/HEAD`, then `init.defaultBranch`, then the literal `KWT_TRUNK_LAST_RESORT`. Every step after the first **warns** and does not refuse, so a guessed trunk still runs. The initializer therefore **confirms** it up front (§ 1.3, row 1) rather than letting the chain decide. |

Which knobs the environment may override, and which it may not (`POST_MERGE_PREP`, the glob arrays), is [`contracts/config-seam.md`](contracts/config-seam.md) § 2's declaration-shape rule.

**The substitution keys on the HEADER KEY, never on a value shaped like the template's example.** A substitution that
matches nothing fails *silently*, and every created item then carries the template's example
identifier under a real-prefix filename — which is how one project produced a whole board its own
drift report flagged. This is contracted in
[`contracts/issue-creation.md`](contracts/issue-creation.md) § 2.

### 2.2 The status folder set

The lifecycle is the set of directories under `progress/`: the names in `KIT_STATUS_FOLDERS`
(`scripts/lib/status-folders.sh`, the one declaration), plus `history/` for the rotated log
(`KIT_BOARD_DIRS`, in the same file).

**`declined/` is terminal and is not swept.** A card lands there when it was considered and
**refused**, and — like `blocked/` — the mover **requires a `--note`**, because *a decline with no
recorded why is a deletion with extra steps*. `archive.sh` does not touch it (the sweep exists to
keep the ACTIVE board shallow; this column's whole value is being browsable), and the drift report
reports its **depth** as a **count only** — a refusal is not work left undone, so the depth never
changes the verdict.

**"Not counted against the verdict" is not "not checked".**
The drift report's `[a]` arm — folder versus last-Activity entry — **does** read `declined/`, and
must. A declined card is tracked, published and browsable, which is exactly what
[`contracts/drift-report.md`](contracts/drift-report.md) invariant 1 means by a *live item*; `[a]` is
the only arm that can see a **hand-move** at all.

**THE ONLY COLUMN `[a]` EXCLUDES IS `done/`, and the exclusion is written down beside the arm** —
it is off-board and can be huge, and the arm has a time budget. That argument does not transfer to
`declined/`, which is small and whose whole purpose is being read. **An exclusion with no written
reason is indistinguishable from an oversight**, so `[a]` derives its columns from `STATUS_FOLDERS`
minus a **named** skip list: a column added later is checked by default, and leaving one out costs
somebody a sentence.

**`setup.sh` WARNS about a later-added column rather than failing.** An upgrade adds a new column's keep
file only when it has a manifest to read (without one the file is a merge item), so a tree can hold the
newer `setup.sh` and still miss the newest column: *one `mkdir` behind*, not broken. A hard failure there reddens every routine fresh clone over a state the
adopter has not been told to fix yet, and a red everybody learns to ignore is worse than no check —
so the original columns stay failures and `setup.sh` carries a second, named list of the ones added
since, each warning with the exact remedy. The name moves out of that list once no supported tree can
still be missing it.

**The set has one variable, and not every file takes the whole of it: the first rows derive it, the
rest name columns, and they do not all hold the same ones.** The table is the list; the divergence
column is the part that matters, because *"apply one edit N times"* is the wrong model for what is
left to open by hand.

| File | What it holds | If it is missed |
|---|---|---|
| `scripts/lib/status-folders.sh` | **the declaration**: `KIT_STATUS_FOLDERS`, the set `\|`-separated in lifecycle order, and `KIT_BOARD_DIRS`, the set plus `history/`. A landing reads the declaration as text from the trunk's copy of this file (`lib/board-properties.sh`) and, for a trunk older than the file, from that trunk's `check-board.sh` | the carriers below that derive from it all follow it; this is the one edit for a column they take whole |
| `scripts/move-issue.sh` | the full set, **derived** from the declaration at every site — the target whitelist, the usage text, the error message that lists legal targets, and the note-scan regex, which carries it **twice** in one expression | nothing: a column added to the declaration is accepted |
| `scripts/check-board.sh` | the full set, as `STATUS_FOLDERS`, loaded from the declaration — **and its arms do not all read all of it.** `[d]`, `[i]`, `[u]` and `[a]` derive from the constant; `[a]` subtracts a named skip list (`done/` only, for the budget); `[b]` and `[k]` each read ONE column by name; `[g]` derives from the constant for its scaffolding classes but reads the two landed columns (`qa_complete`, `done`) by name in its day-one-work class, as `[j]` and `[m]` do; `[f]` reads `done` and `qa_complete` by name in its `[f3]` check and `dev_complete` in `[f7]`; `[l]` `[p]` `[q]` `[r]` read the constant through `lib/board-properties.sh`. *So widening the constant is necessary and is not sufficient: an arm holding a literal goes on answering about the old set while the constant beside it reads correctly.* | the new column is invisible to the drift report — or, worse, invisible to one arm while the others see it, which reads as a clean board rather than as a gap |
| `scripts/subtask.sh` | the set **minus `done`**, derived from the declaration (usage text, target check and the search across statuses), on its `move` arm — a subtask tree reaches its terminal home under `progress/done/subtasks/<parent>/` via the sweep, not by a move. `declined` is a terminal slice target and needs its reason; a declined parent's tree is not swept, so its slices stay under `progress/subtasks/<ID>/` and the open ones are declined with it | nothing: a column added to the declaration is a subtask target, `done` apart |
| `setup.sh` | the set **plus `history/`** (`KIT_BOARD_DIRS`), as the directories it CHECKS FOR — it creates nothing (it only tests `-d` and warns or fails). **A bare `grep -c mkdir setup.sh` is NOT the derivation and stopped being one**: the file now PRINTS a `mkdir` inside a warning's remedy text, so the grep returns hits for a script that still executes none. Read the hits, do not count them. **It carries a SECOND list**, of the columns added since the kit's original board, which downgrade from failure to a warning naming the remedy | **setup.sh stops noticing.** A tree missing the new column passes its check silently, because the column it would have failed on is not in the list it walks. **And the mirror error costs more:** adding it to the first list alone hard-fails every existing adopter's fresh clone on an upgrade they have not read yet. *Neither is "a fresh clone is missing the directory" — that is `kit-init.sh`'s row below, which is the file that creates the board* |
| `scripts/test/lib/fixtures.sh` | the set **plus `history/`**, iterated to build its sandbox board — **a literal on purpose**: a builder's list that drifts fails loudly, and a harness that derived it from the declaration it tests would agree with a wrong one | the harness builds a board the project no longer has |
| `scripts/kit-init.sh` | the set and the board's directories, **derived** from the declaration, as the board it creates; its self-check moves a scratch card through `in_progress` and `dev_complete` **by name** | the board is created with the declared columns; the self-check fails when one of those two is renamed |
| `scripts/lib/lived-probe.sh` | **nothing — it is PARAMETERISED**, and is in this table so that a maintainer who derives the carriers and meets it knows it needs no edit. The caller passes the columns, precisely because `kit-init.sh` and `check-board.sh` hold their sets in incompatible types (a bash array and a `\|`-delimited string). | nothing; it grows for free |
| `scripts/lib/kanban-worktree.sh` | `qa_complete` and `declined` **by name**, in `kwt_open_subtasks` — the one reader of "which slices of a parent are still open", shared by the mover, the lander and the sweep | a slice that reaches a new terminal column reads as open, and its parent is refused over it |
| `scripts/lib/qa-gate.sh` | `STATUS_FOLDERS` as the trunk's declaration holds it — **and the columns `todo` and `dev_complete` as literals in executing code**, as the git-history pathspecs `:(glob)**/todo/<id>-*.md` and `:(glob)**/dev_complete/<id>-*.md` that find the commit a card left `todo/` and the commit that put it in `dev_complete/` (the `forks:` drift and attribution windows), and again in the refusal text | a renamed `todo` or `dev_complete` finds no departure commit, so the window has no start and the check reports itself unrunnable while the constant beside it reads correctly |
| `scripts/lib/mutants.sh` | `dev_complete` **by name**, in executing code: the `git ls-tree` pathspec that finds the card whose branch a mutant check reads, and the line that says the card is not there | a renamed `dev_complete` finds no card, so the mutant check reports that it did not run |
| `scripts/lib/addon-check.sh` | `KIT_STATUS_FOLDERS` as the sourced declaration holds it, **read** to note a `move-check.d/<name>/` that is no status folder — a reader of the declaration, not a copy | nothing: it follows the declaration |
| `scripts/lib/modules.sh` | the declaration, **read** from `lib/status-folders.sh` as text (`_kit_mod_status_folders`) — **and `qa_complete` as a literal**, compared where it decides which landing script a module's move check needs | a renamed `qa_complete` leaves that comparison answering about the old name while the read beside it is correct |
| `scripts/lib/board-properties.sh` | `STATUS_FOLDERS` as the trunk's declaration holds it (`kit_bp_load_declarations`) — **and the landed columns, `done` and `qa_complete`, by name** in its `for pcol in …` loop (arm `[p]`'s landed subset) | the arm answers about the old landed set: a card in a new landed column is not counted as landed |
| `scripts/kit-upgrade.sh` | `in_progress`, `dev_complete` and `blocked` **by name** in the loop that re-checks open cards, and `todo` for the cards it only counts | a renamed or added open column is never re-checked, and the upgrade reports the cards it did not read as fine |
| `scripts/githooks/pre-commit` | `qa_complete` **by name**, in executing code: the staged-add pathspec `progress/qa_complete/*.md` that finds a card entering the column, and the `progress/qa_complete/*/*` case that skips a slice's tree | a renamed or added terminal column is never checked at its first commit, while the constant beside it reads correctly |
| `scripts/read-verdict.sh` | `dev_complete` **by name**, in the comparison that adds a note when the card's branch is in no ref of this clone | the note that the branch was not read stops appearing |
| `scripts/hygiene/staleness_greps.py` (optional, Python) | `progress/done/` as a path literal, in the test for "this card has landed" | a landed card is not recognised, and a stale claim about it goes unflagged |
| `.claude/skills/orchestrate/SKILL.md` | the **RUNNABLE** columns, derived by exclusion: `ls progress/*/` lists every column, and the skill sets aside what it prints under `done/`, `declined/` and `history/`, the terminal ones (`progress.md`, its skeleton and `scripts/kit-init.sh` carry a listing that keeps `declined/`). The exclusion is **written in prose** beside the command (a terminal column is not runnable), so the next reader meets a decision rather than a silence | a new terminal column is LISTED as if it were runnable, and a reader is told work is waiting where none is. **The cost of the other direction:** an omission that is correct and an omission that is a miss look identical, so an exclusion here must be WRITTEN or it will be re-litigated every time |

**Other files name columns without carrying the set, and they are not all the same kind.** None is a
row above; none is safe to ignore; and what a lifecycle change costs each one differs:

- **They perform a transition and name its two ends.** `scripts/archive.sh` moves
  `qa_complete` → `done` and **refuses rather than creating a missing `done/`**;
  `scripts/finish-pr.sh` moves `dev_complete` → `qa_complete`. **A change to any column one of them
  names touches it** — which is checkable per column, and is not a question of where in the flow the
  column sits.
- **They create into one column.** `scripts/new-issue.sh`, `new-bug.sh` and `new-refactor.sh` name
  `todo` as their creation target and refuse without it — a rename of `todo` breaks every creator,
  and neither recipe below finds them.
- **They mention one column in a comment or an example string.** `scripts/verify.sh` names
  `dev_complete` in a comment and an echo; `scripts/githooks/commit-msg` names `qa_complete` inside
  an example subject in its refusal help; `scripts/lib/config-lib.sh` names `in_progress` in a
  command it prints; `scripts/lib/progress-record.sh` and `scripts/register-commit.sh` name a column in a header example; `scripts/lib/agent-record.sh` names `qa_complete` in a command it prints and `scripts/lib/branch-rev.sh` in a comment; `scripts/read-verdict.sh` names both in its header comment (it also compares `dev_complete` in code — its row above). **Nothing breaks if these are missed — the text simply goes stale**, which is the cheapest
  class here and the easiest to leave for years.
- **THE AGENT-FACING TREE UNDER `.claude/` NAMES COLUMNS TOO, AND IT IS THE LARGEST CARRIER OF THEM.**
  The workflow runners emit `move-issue.sh <id> <column>` invocations and describe the board in the
  briefs they hand agents; the item templates state where a card sits at each stage; the role docs and
  worker definitions name the columns their hat moves between; the skills that walk the flow are the ones `grep -rlE 'in_progress|qa_complete' .claude/skills/` returns. **Most of them carry
  the set MINUS `done`** — a runner brief and an issue template describe the working lifecycle, and
  nothing there closes an issue — **and none spells the mover's legal target list: `.claude/roles/pm.md`
  points at `./scripts/move-issue.sh --help`, which prints the complete set, `done` included.** Derive the carriers
  (`grep -rl in_progress .claude/`) rather than trusting the quantifier. **What a missed column costs here is a WRONG INSTRUCTION rather than a
  broken script:** the agent is told to move an issue to a column that does not exist, and the failure
  surfaces as the mover refusing mid-run, at whatever hour the run reached that step.

Derive both populations, and do not trust a single-column probe:

```sh
grep -rlE '(todo[|, ]+in_progress|STATUS_FOLDERS)' scripts/ setup.sh .claude/   # carries the SET
grep -rlE 'in_progress|dev_complete|qa_complete'   scripts/ setup.sh .claude/   # names ANY column
```

Neither returns `setup.sh` (it loads the declaration) or `scripts/hygiene/staleness_greps.py` (it names `done/`
alone), both rows above.

**THE `.claude/` OPERAND IS NOT DECORATION AND MUST NOT BE DROPPED FOR BREVITY:** much of this seam
lives under `.claude/`, and a derivation whose SPACE is hand-bound answers a smaller question than the
one it appears to answer, and answers it confidently.

*The second pattern deliberately omits `todo` and `done`. `done` is a shell keyword, so it matches
loop terminators; it is also the tail of `progress/done/`, so most of what a bare `done` finds in
`archive.sh` is **path literals — the seam itself**. Either way a bare count answers a question about
the language and the paths rather than about the seam, which is why the pattern uses the three column
names that are neither.*

**What is left to open by hand is § 4.5.**

### 2.3 The gate command

`scripts/verify.sh` is the **single invocation** every role uses (*"no role re-derives commands from
prose"*). Its *shape* is the kit's; its *content* is yours. Replace the **declared gate table** and
keep the frame, including the always-on floor that a narrowed run cannot switch off.

### 2.4 The role set — more places than the adapter's two tables

Two tables live in the **adapter** and must agree with reality: the role set (one row per role doc)
and the commit prefixes (one row per legal tag). But **several files carry the role set** — the
table below is the list, and the table is the count — and naming only the adapter's two is how a set
drifts: a hook that accepts a role the board mover does not leaves the seat that holds it
unable to move a card, borrowing another hat.

**THE TABLE HAS TWO REGISTERS AND THEY BEHAVE OPPOSITELY.** Some rows are seams that hold the kit's
own role set as a literal: no tool rewrites them, and a project's set is its difference from that
literal, written in `process/ROLES` (`kit-init --roles` writes it there). Others are documentation the
project writes by hand. A reader who cannot tell them apart can go wrong in two opposite directions:
edit a seam's literal to add a role, which an upgrade then hands back as a merge, or expect a tool to
fill the adapter's tables. The `Kit literal?` column is the register.

| File | Register | Kit literal? | What it holds | Note |
|---|---|---|---|---|
| `scripts/githooks/commit-msg` | **ENFORCING** | yes | The expression the hook enforces | Kept as a named variable **on its own line** so it can be *derived*, never re-hardcoded. **This row is the source the other enforcing rows' defaults copy**, and it is the BASE layer: the hook extends it at run time with the layers below |
| `scripts/move-issue.sh` | **ENFORCING** | yes — **of a DEFAULT, not of the whitelist** | **One value: `ROLE_SET_DEFAULT`.** The whitelist and both error messages now derive from the hook at run time through [`lib/role-set.sh`](../scripts/lib/role-set.sh)'s `kit_role_resolve`, and the usage text through `kit_role_display` | A role missing here cannot move the board **at all**. **Preserve the derivation**; the default is the part that drifts, so correct IT. **The remaining literal is reached only when the hook is UNREADABLE, which is why it is a default and not a copy**: a literal beside a readable authority can drift from it, one reached only in the authority's absence cannot. The project's own set is read through `lib/role-set.sh` from the hook and `process/ROLES` (`kit-init --roles` writes the difference there and edits no script), so this literal stays the kit's own default and is never rewritten for a project |
| `scripts/check-board.sh` | **ENFORCING** | yes | The attribution scan — it **derives** the base from the hook and extends it with the layers read from the same source, with a literal fallback for the base | **Preserve the derivation**; the fallback is the part that drifts, so correct *it* |
| `scripts/subtask.sh` | **ENFORCING** | yes — **of a DEFAULT, not of the whitelist** | **One value: `ROLE_SET_DEFAULT`.** Its `move` arm's whitelist and both error messages derive through `kit_role_resolve`; its usage text derives through `kit_role_display` | Validated **before** any mutation: an unvalidated role reaches the commit subject, the hook rejects it mid-operation, and the shared kanban worktree loses the move. **Same shape as `move-issue.sh` above** |
| `scripts/register-commit.sh` | **ENFORCING** | yes — **of a DEFAULT, not of the whitelist** | **One value: `ROLE_SET_DEFAULT`.** Its `--role` check derives through `kit_role_resolve` before the kanban worktree is touched | **Same shape as `move-issue.sh` above** |
| `PROJECT.md` | DOCUMENTATION | **no** | The *Roles — active vs parked* table, one row per role doc | The project-facts sheet requires the table and no tool writes it, so it goes stale by hand like the adapter's. |
| The adapter (`AGENTS.md`) | DOCUMENTATION | **no** | The human-readable role table + the commit-prefix table | The source of truth a reader consults. No tool writes it: it is `REPLACE`-class and the project writes it |

**The set has layers, and a layer is a file.** [`lib/role-set.sh`](../scripts/lib/role-set.sh) reads
the **base** (the hook's `ROLE_PREFIXES` line, the first row above), then `process/ROLES` (the
project's own changes, one `<Tag> [text]` per line), then `process/roles.d/<name>` (one file per
add-on that brings roles of its own). Every reader goes through it, so a role added later is **one
file or line added** and an add-on's role withdrawn is **that file removed**: no seam is edited. A
`-<Tag>` line takes a role out of the set built so far; `kit-init --roles` writes one in
`process/ROLES` to drop a base role. A line that is not a plain tag is skipped, and
its role is then refused by the hook. `process/ROLES` ships with **no role line** on purpose: an
upgrade adds a new file, and a populated one would widen the set a project had chosen. A base that
is unreadable still reads as unreadable, never as the additions alone.

**`scripts/lib/role-set.sh` gets no row, deliberately: it holds the POLICY, not the set.**
`kit_role_set` reads the layers (through `kit_role_extend`), `kit_role_display` renders them for
usage text, `kit_role_resolve` resolves the set an operator-supplied `--role` is checked against and
reports whether it derived or defaulted, and `kit_role_member` is the membership test. **A file that carries no copy of the set is
not a place the set can go stale**, so listing it here would put a row in a staleness register for
something that cannot go stale — and would invite somebody to move a default into it.

**A DEFAULT MUST ANNOUNCE ITSELF, and that is what keeps it out of this register.** The moment a
fallback is presented as *this project's set* it is a false claim about this tree, which
[`contracts/issue-creation.md`](contracts/issue-creation.md) § 3 forbids. `check-board.sh` names
its fallback set in its output, and the `--role` arms do the same.

**Adding a role after day one touches these, in this order, and nothing else:**

1. `process/ROLES`: one line, `<Tag> [what the seat does]`. Commit and push it: the board is committed
   from a copy of the trunk and `check-board.sh` reads the trunk, so both read the layer there. A role
   an add-on brings is a file under `process/roles.d/` instead. No hook line, no `ROLE_SET_DEFAULT`
   and no `kit-init` run: those are the base and its fallbacks.
2. The adapter's role table and commit-prefix table (DOCUMENTATION).
3. `PROJECT.md`'s Roles table, one row.
4. The role doc, `.claude/roles/<role>.md`.

`bash -c '. scripts/lib/role-set.sh; kit_role_set .'` prints the set every reader above uses.

**A human-partnered seat has no ladder row.** A role that is no dispatched worker (a person's own
hat, worn in session) takes steps 1 to 4 and no more: no `.claude/agents/` file, no row in the
ladder (`process/MODELS.md`), no `set-models.sh` class. Arm `[s]` compares pins with ladder cells and counts
the ladder's rows still `<fill in>`, so a role with no row is not reported.

**Derive the register of seams that carry the kit's role set rather than trusting this table to be current**
— the table is the statement of intent, the recipe is the measurement, and a disagreement
between them is a finding:

```sh
ROLES="$(sed -n "s/^ROLE_PREFIXES='\(.*\)'/\1/p" scripts/githooks/commit-msg | head -1)"
grep -lF -- "$ROLES" scripts/*.sh scripts/githooks/*        # the ENFORCING register
```

**BOTH DIRECTIONS OR NEITHER, and the second one is the one this recipe was missing.** *Does the
correct list appear* is a different question from *does an incorrect one survive*, and only the
first was ever asked. When the set changes (a hand edit of the hook's line, or a project an older
initializer rewrote), the survival question is the one that matters:

```sh
# THE NEGATIVE DIRECTION, and it is SHAPE-INSENSITIVE on purpose: find every alternation of
# role-shaped tokens anywhere in the tree, normalize the spacing away, and report the ones that
# are NOT the declared set. Not "does the old set survive" — the old set is whatever it was, and
# after a rename nobody remembers it. The question is: does anything here disagree with the hook?
grep -rnoE '[A-Z][A-Za-z]+([[:space:]]*\|[[:space:]]*[A-Z][A-Za-z]+){2,}' \
     scripts consumers setup.sh .claude 2>/dev/null \
  | awk -v ok="$ROLES" -F: '
      BEGIN { n = split(ok, M, "|"); for (i = 1; i <= n; i++) mem[M[i]] = 1 }
      { a = $0; sub(/^[^:]*:[^:]*:/, "", a)
        gsub(/[[:space:]]*\|[[:space:]]*/, "|", a)
        if (a == ok) next                                  # agrees with the hook
        k = split(a, T, "|")                               # …otherwise: is it a ROLE set at all?
        for (i = 1; i <= k; i++) if (T[i] in mem) { print; next } }'
```

**THE MEMBERSHIP TEST IN THAT `BEGIN` BLOCK IS NOT TIDINESS, and it is derived rather than typed.**
Without it the search returns every markdown table header in the tree — `| Chunk | Covers |
Entries |` is the same shape as a role alternation — and a recipe that reports forty lines to find
two is a recipe nobody runs twice. Keeping only alternations that **share at least one member with
the declared set** is what separates a candidate role set from a table, and it needs no name list:
the discriminator is the hook.

*What it legitimately reports, and why neither is filtered away: the harness holds the SHIPPED set
deliberately, as the value it asserts the kit ships, and it holds fixture sets that are nobody's
project — its hits under `scripts/test/` are those two kinds. Read the hits. **Do not add an exclusion list** — that is the
shape this whole section is about.*

**On a tree whose set changed it finds what a `grep -lF` for the set cannot:** the set space-padded in a
`--help` header, and a hand-typed partial subset in a usage line. Usage and help text render from the
hook through `kit_role_display`, so there is no copy to drift.

**So the class is not "a padded copy" — it is "a copy in any shape a literal search does not
match",** and there is no reason to think the known shapes are the end of the list. That is the
argument for rendering from the seam instead of matching harder.

**And a literal search is SHAPE-SENSITIVE, which is how the class survives a green run.**
`grep -lF -- "$ROLES"` matches one spelling of the set. A second copy of the same list written `PM | Dev | QA | …` — space-padded, in the same file as a
copy that matched — gets the file into the register while it keeps a stale list. **A derivation cannot
detect a copy in a shape it does not match, and it reports the file as handled either way.**

So the register is checked by **two derivations that do not share a matcher**, and a disagreement
between them is the finding — never a reason to widen one of them until they agree:

| derivation | what it sees | what it is blind to |
|---|---|---|
| `grep -lF -- "$ROLES"` | the set in exactly the shipped spelling | any other spacing, any partial copy, any copy assembled at runtime |
| the tool's OWN OUTPUT — run `--help` and read what it prints | what the operator is actually told, whatever produced it | a copy that is never printed |

*The second one is why the harness (`scripts/test/cases/kit-init.sh`, in the `selftest` pack until it is unpacked) carries
`case_help_advertises_exactly_what_the_role_arm_accepts`: it parses the advertised set out of `--help`
and compares it to what `kit-init` was told on its command line, so neither operand is read through
an expression the kit ships. **The case that already asserted "no seam keeps the old set" could not
catch this**, because it derives its own operand set with `grep -lF`, the literal matcher.
An instrument that verifies with the subject's derivation shares the subject's blind spot by
construction; see [`doctrine/instruments.md`](doctrine/instruments.md) § A.4.*

**The remedy of first resort is not a better matcher — it is one fewer copy.** A list rendered from the
seam at print time cannot drift, as the movers' usage text is.

**THE GLOB IS NON-RECURSIVE AND THAT IS LOAD-BEARING, not brevity.** A recursive `grep -rlF`
over `scripts/` returns the enforcing seams **plus `scripts/test/lib/fixtures.sh`**, the harness, which
asserts what the kit SHIPS. The non-recursive glob excludes it **by shape**, so there is no exclusion
list to keep in step with anything.

**AND A THIRD REGISTER: FILES THAT CARRY ONE *MEMBER*, NOT THE SET.** The table above is about the
role *set*. A separate and easier-to-miss class is a script that hardcodes a single role because it
always acts as that seat. Those files do not carry the alternation, so **no set-based derivation
finds them**, the recipe above included. And `kit-init --roles`, which takes a role out of the set by
a `-<Tag>` line in `process/ROLES`, leaves these tags naming roles the project no longer declares.

They are graded by what a wrong tag costs, because the costs are not comparable:

| Class | Members | Cost when the tag is not in the declared set |
|---|---|---|
| Carries one member as a **KNOB DEFAULT** | `scripts/archive.sh` (`ARCHIVE_ROLE`), `scripts/subtask.sh`'s `new` arm (`SUBTASK_ROLE`), `scripts/finish-pr.sh` (`FINISH_PR_ROLE` — its squash subject and its board advance), `scripts/kit-init.sh` (`KIT_INIT_ROLE`, default the pre-role hat of `contracts/role-gate.md` § 2a) | The project names the seat; the script refuses up front if the tag is not declared, naming the knob. **Except `scripts/release.sh` (`RELEASE_ROLE`)**, which does not check up front: the hook rejects it at the release commit and the script restores the bumped files. **Every other enforced tag takes this shape:** a tag the hook meets mid-operation loses the move inside the shared kanban worktree |
| Carries one member as a **`--role` DEFAULT, with no knob** | `scripts/subtask.sh`'s `move` arm (`Orchestrator`) | Checked before any mutation, so on a tree that withdrew the role every move without `--role` refuses — pass `--role` |
| **Mentions** a member in a comment or recovery text | Several, and cheapest — with one exception worth naming: recovery text that tells the operator to re-run with the role that was just **rejected** is a loop, not a remedy | A reader follows advice that cannot work |
| Names a member in an **EXAMPLE THAT `--help` RENDERS** | Several, and still cheap to fix — but **not deferrable**, see below | The tool prints a **copy-pasteable command that fails**, in the output an operator is most invited to run |

**An example `--help` renders is program output**, not a comment that goes stale quietly: it is the one text
an operator is invited to copy, and on a tree that withdrew the named role it is an instruction that fails.
The remedy is not to delete the example:

> **Keep the example runnable, and let it cite the authority that is already beside it.** The header
> that renders these examples also renders the legal set — so the example names a real role, and one
> line says that the role shown is an example value and that the rendered set above is what this tree
> accepts.

**The label is not free text — it carries a MACHINE TOKEN, declared here rather than read off the
files it currently guards**: a token derived FROM the instances it checks could not see them all
drift together in silence. That is the same argument the *"never derive the tag from the set"* rule
below makes, applied one level up. The self-test derives the literal from the marker block rather
than typing it a second time.

<!-- ROLE-EXAMPLE-LABEL-TOKEN:BEGIN — anchored on the MARKERS, not on the sentence they wrap:
     prose is not an anchor, for the reason contracts/issue-creation.md's CLI-SHAPE-EXEMPT-CLASSES
     block already gives. Move them together; do not delete one without the other.
     THE TOKEN IS THE LAST BACKTICKED SPAN BETWEEN THE MARKERS, and the sentence is written to end
     on it. "The FIRST span" was the obvious rule and it is wrong here: the sentence has to name the
     flags it is about, so the first span is `--help`. A derivation that took it would declare the
     token to be a flag name, find it in every usage line in the tree, and pass forever — the
     silent-green shape this whole block exists to prevent. Keep the literal last; the self-test
     asserts the span count so a second trailing span cannot slip in unnoticed. -->
Every shipped header block whose `--help` rendering puts a declared role name in a `--role` argument
position must also carry this literal, verbatim, in that same rendering: `IS AN EXAMPLE VALUE`
<!-- ROLE-EXAMPLE-LABEL-TOKEN:END -->

*Why not the two obvious alternatives.* **Placeholdering every example** (`--role <R>`) protects the
minority of trees that withdrew the role by costing every reader a runnable line forever — and a
runnable line is what an example is for. **Declaring examples illustrative in a contract sheet** puts
the caveat where the copying operator will not be standing. **The kit's own rule puts the label on
the example**, which is the only place that reaches the person about to paste it.

**Never derive the tag from the set** — `${ROLE_PREFIXES%%|*}` and its cousins. These tags carry
**seat identity**: `[Orchestrator]` on the archive sweep means session-close housekeeping, `[QA]` on
`finish-pr.sh` means the review seat landed it. A derivation attributes all of them to whichever role
sorts first and writes a false actor into history permanently — and an adopter's set may legally have
one member, so a derivation cannot express a distinction its source does not contain. Knob, plus a
refusal before the first mutation: [`lib/role-set.sh`](../scripts/lib/role-set.sh) is the one
implementation of both.

Change one, change them all — **and the row count is this table, never a number in the prose above
it** (`doctrine/staleness.md` § C). Contract: [`contracts/config-seam.md`](contracts/config-seam.md).

### 2.5 The two project files the kit points at

The manual names no filenames except through these two roles:

| Role | This kit's default | You supply |
|---|---|---|
| **The project doc** — what the project is, stack, quality bar, binding gates, credentials | `PROJECT.md` | Your equivalent. |
| **The project adapter** — the project's own law and the role set | `AGENTS.md` (Claude Code and every harness that honors the `AGENTS.md` convention read this filename). **The kit ships a bootstrap stub at that path, not a default adapter** — `REPLACE`-class, see § The second axis: DISPOSITION. | Your adapter, pointing at `process/MANUAL.md` in its first paragraph. Build it from `process/templates/AGENTS-adapter.template.md` and **overwrite** the stub. |

### 2.6 What counts as CODE

The one definition the manual cannot supply: which paths make a change *"code"* (branch + landing
gate) rather than *"metadata"* (direct to trunk). **The mechanically enforced seam is
`scripts/config.sh`'s `CODE_GLOBS`** — `scripts/githooks/pre-commit` reads it from there, never
from the adapter, and carries no project-owned part of its own. State yours **as globs**, because a
boundary you can compute with one `git diff --name-only` is a boundary that survives a busy
session. The adapter's own CODE row (`process/templates/AGENTS-adapter.template.md`) points at
`scripts/config.sh` the same way its TEST_GLOBS row already does; its prose is documentation of
your answer, not a second place to declare it.

### 2.8 `.claude/settings.json.example` — COPY, and activating it is the decision

It is the opt-in harness hook wiring; the command in [`MANUAL.md` § The default path is lite](MANUAL.md) lists what it wires, so
no second list is kept here. One of those hooks records, around every Bash call, the agent that made each commit, which
`finish-pr.sh` reads to refuse a QA verdict committed by the same agent, in the same session, as the code
([`process/contracts/agent-record.md`](contracts/agent-record.md)).
**Copy it as it stands — and the human makes the copy.** In your own terminal, at the project root, run
`cp .claude/settings.json.example .claude/settings.json`, then restart the session (on day one
`kit-init.sh` makes the copy itself unless `--no-hooks` is passed); an agent is refused the write, as the example's own `_README`
says. The decision it asks of you is *whether to activate the hooks at all* —
they execute shell on tool use and at session start — not what to put inside it.

**It is not CONFIGURE:** it holds no trunk name, code-path glob, project filename or role-prefix list
to replace. The trunk policy lives in the adapter, and the file's own
`_WHERE_THE_TRUNK_POLICY_ACTUALLY_LIVES` key says so.

**`.claude/settings.unattended.json.example` is COPY too, and it is a SEPARATE file, not a key
inside the one above.** It denies the harness's interactive-question tool for a launch nobody is
watching, sets `env.KIT_UNATTENDED=1`, and wires a **Stop hook** (`scripts/hooks/stop-ask.sh`)
that blocks a turn once when it ends on an unaddressed question, naming `scripts/ask.sh` as the
route, and blocks a stop once per NEW harness permission denial, naming the route round it (the
refusal covers that spelling only, a refused file excepted; run the command the skill gives, as written, one per call) —
opt-in, passed at launch rather than copied into `.claude/settings.json` by default,
because the same deny and the same block are wrong for an attended session. Name which profile a
launch uses in the adapter (`process/templates/AGENTS-adapter.template.md` § What is ON and what
is OFF here); the mechanism it pairs with is `scripts/ask.sh` (§ 2.10 below) and, inside `/start`,
`KIT_UNATTENDED` (`.claude/skills/start/SKILL.md` § 4). See
[`process/contracts/stop-ask.md`](contracts/stop-ask.md) for the hook's contract.

### 2.9 The drift-report thresholds

The bounds the drift report needs are seams, not contract terms, and **are neither repeated here as
digits nor counted here.** Read them from where they are declared: the depth at which the
reviewed-and-done column is *due for a sweep* is `scripts/config.sh`'s `QA_COMPLETE_THRESHOLD`
(`check-board.sh` holds only a fallback default), and the sizes at which the running log is *due for
rotation* — its current section and the whole file, separately bounded — are named constants at the
top of `scripts/check-board.sh`. The **section**-size one is deliberately
reused as the index trigger in [`doctrine/lookup-tables.md`](doctrine/lookup-tables.md) § A.1, so
that one idea does not carry two numbers.

### 2.10 `scripts/ask.sh` and `PROJECT.md`'s `principal:` — the non-blocking route

`PROJECT.md` § *Who answers when nobody is watching* names the principal and their channel —
`<angle-bracket>` blanks like every other `PROJECT.md` fact, so they are inside
`scripts/check-board.sh`'s FILL scan (its `[g]` arm reads the whole file for unfilled blanks), and
the arm also reads `principal:` on its own line through the same reader `ask.sh` uses
(`scripts/lib/pm-field.sh`), accepting the literal `nobody` as filled. `scripts/ask.sh` reads the
declaration; it does not duplicate it. Fill it on day one alongside the rest of `PROJECT.md` (`process/SEED.md` step
3) or `ask.sh` refuses.

---

## 3. PATH-PINNED — deliberately NOT moved

| Path | Why it stays exactly there |
|---|---|
| `.claude/**` (roles, skills, agents, workflows, templates, the settings example) | **Harness-mandated.** The agent harness reads this path: hooks are wired from its settings file, skills and agents are discovered by directory. Moving any of it under `process/` **breaks the harness**, so the kit classifies it in place rather than by location — **with an in-file marker for the role docs, agents, workflows and templates, and by the `Class` column of `.claude/skills/README.md`'s provenance table for the skill directories** (see § The one file classification convention for why the skills differ). |
| `scripts/**` | **Reference stability.** The role docs, the skills, the manual and the scripts' own output cite `./scripts/…`, pointers whose only job is to be typeable and searchable, and the hooks path is configured relative to it in every worktree. Relocating the tree buys a tidier listing and invalidates every citation. **Do not "tidy" this.** |
| `progress/`, `progress.md`, `ARCHIVE.md` at the repository root | The board is meant to be seen on a plain listing and rendered by a forge at the root; the scripts resolve it from the root. Root placement is the feature. |
| `requirements/` at the repository root | The **directory** is path-pinned project content, for the same root-placement reason — but the two documents it holds define **formats that travel** (§ 1.2). Path-pinned and partly-COPY are not in tension once said in one place. |

---

## 4. THE DEBT LIST — what is still entangled in THIS seed

**These are known, unpaid, and honestly stated** — the debts that survive an extraction are the ones nobody
wrote down. None blocks an adoption; each costs the adopter
an edit they must be told about. **Every entry is phrased as a property you can CHECK in your own
copy**, because a debt list that describes somebody else's tree is the same defect as a transcribed
census. A number missing here is a debt since paid; numbers are not reused. An entry headed *settled* or
*closed* is paid too, and is kept for the reason it records.

### 4.2 Role docs are kit workflow that accretes project law — settled
An implementer or reviewer role doc naturally accretes project duties **inside** its Definition-of-Done and
review checklists: a transferable **workflow** wearing project **law**. Every role doc here is `KIT`
(`grep -l 'KIT-CLASS: MIXED' .claude/roles/*.md` returns nothing). *Why the answer was not obvious:* the pull
toward `MIXED` was real, and what resolved it was giving the project law somewhere else to live — the adapter
template's **"Project duties — filled by the adapter"** block, which the dispatched role docs point at — not
deciding the docs were purer than they looked. A home existing is not everything having moved into it.
**Check:** read any Definition-of-Done item that names a file your project does not have.
**Cost if unpaid:** an adopter inherits checklist items citing files that were never delivered.

### 4.4 MOST of the kit's own guards do not travel — and this is the largest live debt
The process's own drift guards — *the adapter's role table matches the role docs*, *the prefix
table matches the hook*, *the retained-evidence index is complete in both directions*, and others —
are **process enforcement written in the project's own test path**. Most cannot travel, so **an
adopter receives those rules without their guards.**

**SOME OF THEM NOW DO TRAVEL.**
`scripts/release.sh` (the `release` pack) refuses to tag a version its notes do not document; `scripts/verify.sh`
reconciles the suite it ran against `GUARD_ENUM` in both directions; and
`case_travelling_scripts_have_a_sheet` (in the `selftest` pack until it is unpacked) holds every travelling
script to a contract sheet in the adopter's own tree. **Derive the debt rather than reading this list as current** — for each rule
below, grep the shipped `scripts/` for a guard that enforces it. *The debt shrinking is the point of
naming it; a debt list that never shrinks was never being paid.*
**Cost:** you rewrite them in your own runner, or you accept unguarded process docs.
**The honest ranking, cheapest and highest-value first:** (1) the contracts-both-ways guard — a new
gate with no sheet, or a sheet whose implementation is gone; (2) the role-set agreement across
§ 2.4's readers (the table there is the count); (3) the retained-index reverse leg (every index link resolves on disk).
**Partial mitigation that DOES travel:** `scripts/test/run.sh` self-tests the *scripts*, and the
acceptance tier's floor-guard assertions are specified in
[`contracts/acceptance-tier.md`](contracts/acceptance-tier.md) even though its implementation
cannot be.

### 4.5 The status folder set is a variable, but some carriers name columns instead of taking it
The configuration seam parameterises the *prefixes*; the *lifecycle* is declared once, in
`scripts/lib/status-folders.sh`, and the carriers that hold the whole set derive from it. The rest
name one column or a fixed subset, so renaming or adding a state (say, a `review` column) still means
**opening each by-name carrier in § 2.2's table and deciding what it should hold** — which is not the
same as applying one edit N times, because they do not all hold the same set.
**Check:** `grep -rl 'qa_complete' scripts/ setup.sh | grep -v '^scripts/test/'` lists the files that
name the column outside the self-test's fixtures. Each is a row of § 2.2's table or one of the files
named under it as naming a column without carrying the set; a file that is neither is a carrier the
table has not met. The by-name carriers are the debt that remains: the probe says what to open,
not whether to.
**Cost if unpaid:** every by-name carrier in § 2.2's table edited by hand, per lifecycle change —
**and the divergent ones decided rather than copied.**

### 4.7 Notification configuration shares the project's environment file — closed
The kit ships no notification, and no kit script reads the environment file, so it no longer reaches
into a file whose policy is the project's.

### 4.8 Kit files still cite an installation's filenames
The configuration seam's header and several script headers point at `AGENTS.md` / `PROJECT.md` by
name. These are *tolerated* pointers: § 2.5 names those two files as configuration seams, which is
the only licence a kit file has to know an installation's filenames.
**Cost:** rename your adapter and these headers read stale.

### 4.10 What an extraction deliberately does NOT do
- **It changes no rule's meaning.** Where a source project's rule cannot generalize, a clearly-marked
  *"Project duties — filled by the adapter"* placeholder states what **kind** of duty goes there — never an
  invented rule.
- **It carries no product fact:** none of a source project's identifiers, paths or product facts.
- **It drops no doctrine reason.** Each § B becomes fill-in instructions, and each rule keeps its reason:
  *the pattern and the why travel; the conclusion's instance does not.*
- **It restructures nothing under `.claude/`.** The harness path is pinned (§ 3).
- **ONE CLASS OF PRODUCT FACT IS DELIBERATELY KEPT: the leaf workers' `model:` pins.** They are a
  vendor's product names, which this section otherwise excludes — kept because the orchestrator's
  provisioning contract promises a plain spawn is correctly provisioned with no action, and a blank
  pin breaks that. **Declared as a carve-out in § 1, beside the COPY table**, outside the directory it
  describes so a re-copy cannot erase it, with the staleness debt named. *An exception that is not
  written down is indistinguishable from an oversight, and this one had been both.*
- **A cross-reference can resolve to a real file and still make a false claim about it** — a sheet
  citing a neighbour for a constant the neighbour does not contain, a citation to a heading that
  does not exist. A manifest's link check cannot catch the shape; only reading the target does.
