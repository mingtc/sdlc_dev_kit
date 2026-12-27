<!-- KIT-CLASS: KIT — contract sheet: the non-blocking ask. See process/EXTRACTION.md. -->
# CONTRACT — the non-blocking ask

## 1. PURPOSE

To give a session a route to a blocking question **that returns**, so a question with nobody
watching to answer it records itself and lets the session keep working, rather than ending on an
interactive prompt nothing will answer.

## 2. HARD INVARIANTS

- **It never blocks.** The call writes the question and a working default, then returns to its
  caller — it does not wait, poll, or hold the session open for an answer.
  *Why:* an interactive question with nobody watching is a hang, not a pause
  (`process/doctrine/orchestration.md` § A.5's unattended corollary).
- **The principal and the channel are read from the project's own declaration, never guessed or
  hard-coded.** `PROJECT.md` § *Who answers when nobody is watching* names both; an undeclared or
  unfilled principal or channel is a refusal, not a default channel invented on the spot.
  *Why:* a question sent somewhere nobody declared is a question nobody will find.
- **One question, one file.** Each call into a directory channel writes exactly one file, named so it
  sorts by time and never collides with another question from the same or a different role, even one
  made in the same second: the name is claimed by creating the file exclusively. A
  channel that names a file is an earlier kit's form, still written to (each question appended) until
  `ask.sh --split` migrates it (§ 5a); `PROJECT.md` offers only the directory.
  *Why:* a question folded into an existing file is a question a later reader can miss; a
  collision silently drops one question's record.
- **The channel is a path inside the repository.** An absolute channel, one with a `..` component, or one whose
  existing components resolve through a symbolic link to a place outside the repository is
  refused (`ask-channel-unusable`), never re-rooted under the repository or written beside it.
  *Why:* a question filed outside the tree is one no later session of this project will find.
- **A STANDING RULING IS NEVER TOUCHED.** `--decision D-NN` writes the register only when that
  entry has NO current ruling (`requirements/DECISIONS.md` § The THIRD state, WITHDRAWN); an
  entry with a standing ruling is left byte-identical, and that ruling — not the working default
  — is what the session proceeds under until the principal answers.
  *Why:* overwriting a standing ruling would let a question provisionally grant its own premise
  merely by being asked — "may I lift D-009?" must not itself lift D-009.
- **The working default is recorded as PROVISIONAL, never as a settled ruling.** Where it lands in
  the requirements register (a WITHDRAWN entry named by `--decision`), it carries a marker a
  machine can recognise, with the question file's own path IN the marker
  (`requirements/DECISIONS.md` § The FOURTH state) — and where the register carries no live entry
  for it, or the entry has a standing ruling, the question file itself is the record, and the call
  says so.
  *Why:* a guess that reads exactly like a ruling is indistinguishable from one, and the next
  reader inherits it as settled.
- **It never commits.** The question file and any register edit are left for the project's
  ordinary metadata-commit route. The principal's `**Answer` block is landed the same way, by the
  first seat that reads it (§ 5).
  *Why:* committing on a session's behalf hides whose decision it was to land the record, and
  when.
- **An answer carries no provenance.** The question file records that an `**Answer` block stands below its `**To answer:**` line and the name the answerer typed in it, never who wrote it: anyone with write access to the channel can add one, and nothing here can tell it from the principal's. The question's own text cannot forge one, because the script refuses a line that opens `**Answer` there (§ 3). A project that needs an answer to be the principal's reads it against the commit that added it.
  *Why:* the file is plain text in a repository; a promise of provenance the format cannot keep reads as a guarantee.
- **Every refusal leaves one countable record**, through `kit_refuse`
  ([`progress-record.md`](progress-record.md) § 1a), naming a stable rule id.
  *Why:* a refusal seen only on a terminal cannot be audited after the session ends.

## 3. REFUSAL CONDITIONS

| Rule id | When |
|---|---|
| `ask-no-role` | no `--role` given |
| `ask-no-question` | no question given |
| `ask-no-default` | no `--default "<working default>"` given |
| `ask-answer-line-in-question` | the question or the `--default` holds a line that starts `**Answer`, the shape of the principal's answer block; `Next:` reword it so no line starts so (quote it with a leading `> `) |
| `ask-format-line-in-question` | the question or the `--default` holds a line that starts `**Points:**`, `- **P<n>:**`, `**Question id:**`, `**Parks card:**` or `# Question from`, the file's own format (§ 5a); `Next:` reword it (quote it with a leading `> `), and give points with `--point` and cards with `--card` |
| `ask-default-not-per-point` | with `--point`, a `--default` before the first `--point`, or two after one; `Next:` one `--default` right after each `--point` |
| `ask-point-no-default` | a `--point` with no `--default` after it; `Next:` add one |
| `ask-point-multiline` | a point or its default holds a line break (a point is one line in the file); `Next:` one line each |
| `ask-decision-with-points` | `--decision` with two or more points (the entry takes one working default); `Next:` ask that point on its own with `--decision`, or leave it off |
| `ask-card-point-unknown` | `--card <ID>:P<n>` names a point the question does not list; `Next:` name a listed point, or leave `:P<n>` off to park on every point |
| `ask-card-repeated` | `--card` names the same card twice; `Next:` one `--card` per card |
| `ask-points-need-directory` | `--point` or `--card <ID>:P<n>` where the declared channel is one file (it stays v1, § 5a); `Next:` ask without them, or the owner declares a directory channel |
| `ask-role-not-declared` | `--role` is not a member of the project's declared role set |
| `ask-no-project-md` | no `PROJECT.md` to read the principal and channel from |
| `ask-no-principal` | `PROJECT.md`'s `principal:` is missing or still `<angle-bracket>` |
| `ask-no-channel` | `PROJECT.md`'s channel line is missing or still `<angle-bracket>` |
| `ask-role-is-principal` | `--role` names the seat `PROJECT.md` declares as principal — the asker may not be the seat that answers; the `Next:` has the route for each case |
| `ask-channel-unusable` | the channel line names no path, or more than one, or a path with no closing `/` whose first folder is not there; or the channel is not a path inside the repository (by its words, or through a symbolic link), is a file that holds other text and no question, cannot be created, or is not writable |
| `ask-card-malformed` | `--card` names something that is not a card id (`<PREFIX>-N`, or a slice's `<PREFIX>-N-sM`), with an optional `:P<n>`; `Next:` re-run with the parked card's id (`ls progress/*/`), or leave `--card` off |
| `ask-decision-malformed` | `--decision` is not an id of the shape the project's `REGISTERS` declares for `requirements/DECISIONS.md` (`D-[0-9]+` as shipped; letters, a hyphen and digits where nothing is declared), or holds a space or a newline; it reaches two patterns, so anything else would match other entries; `Next:` re-run with the register entry's id (`grep '^### ' requirements/DECISIONS.md`), or leave `--decision` off |
| `ask-card-not-found` | `--card` is shaped like a card id but names no card under `progress/` in this checkout; `Next:` check the id, pull the trunk if the card is newer, or leave `--card` off |
| `ask-write-failed` | the question file could not be written |
| `ask-decisions-write-failed` | `--decision` named a live entry but the register write failed |
| `ask-split-alone` | `--split` with any other argument (it asks no question); `Next:` `./scripts/ask.sh --split <file>` alone |
| `ask-split-no-file` | `--split` names no readable file, or a symbolic link; `Next:` name the question file inside the repository |
| `ask-split-no-question` | the `--split` file holds no `# Question from` line; `Next:` name the file that holds the questions |
| `ask-split-outside` | the `--split` file is outside the repository; `Next:` name one inside it |
| `ask-unknown-option`, `ask-unexpected-argument` | a mis-invocation |

**Exit status:** 2 when the arguments are wrong (`ask-unknown-option`, `ask-unexpected-argument`, `ask-split-alone`,
`ask-no-role`, `ask-no-question`, `ask-no-default`, `ask-default-not-per-point`, `ask-point-no-default`,
`ask-point-multiline`, `ask-decision-with-points`, `ask-decision-malformed`, `ask-card-malformed`, `ask-card-repeated`,
`ask-card-point-unknown`); 1 for every other id.

**Not a refusal:** `--decision` naming an id with no live entry in the register, or naming an
entry that has a standing ruling or already holds a working default from an earlier ask. Either way the call still writes the question file and says, in
its output, where the default is (or is not) recorded — a mistyped id or an already-ruled
question does not stop the session either.

## 4. WHAT GREEN MEANS

1. Exactly one question file exists in the declared channel after the call, naming the asker, the
   time, the cards it parks and on which points (when `--card` named any), the question, its points
   with their defaults (when `--point` gave any), the working default, how the answer is recorded,
   and how to answer in the file: in a directory channel, its id and the answer block the principal
   fills (§ 5a); in an earlier kit's file channel, one `**Answer` block added at its end.
2. With `--decision` naming a WITHDRAWN register entry (no current ruling): that entry's ruling
   now carries the working default in the provisional form, with the question file's path in the
   token, and nothing else in the entry changed.
3. With `--decision` naming an entry that HAS a standing ruling, or that already holds a WORKING
   DEFAULT from an earlier ask: that entry is byte-identical to before the call, and the output says
   which of the two it is (a provisional default is never called a standing ruling), and the session proceeds under that entry's own default or ruling, not under the `--default` given, which is a proposal only.
4. Exactly one progress record exists for the call, carrying an `asked=` extra.
5. The call exits 0 and the caller's own control flow continues — nothing waited on an answer.

## 5. MINIMAL INTERFACE

**In:** who is asking, the question, a working default (or its points, each with its default), and
(optionally) a register entry the default could overturn and the cards the question parks, each on a
point or on all of them.
**Out:** one question file's path; where the default is recorded; exit 0.
**Not in:** waiting for or reading an answer, committing, or judging whether the working default
was the right one. Those are the principal's and the project's; `ask.sh` records.

**The project's half: who reads an answer, and what reconciling it means.** A question file is
*answered, not reconciled* while it carries an answer (§ 5a) and no `requirements/DECISIONS.md`
line naming its path was written or edited at or after the answer. A question of several points is
reconciled per point: each answered point by a line citing `<path>#P<n>`, at or after that point's
answer; the bare path reconciles none of them. An ambiguous answer, a header naming another id and a
block appended with no id answer no point, and the report names each for the principal to fix. The Orchestrator is the reader: at
session start it dispatches the PM-hat leg, whose acts record the answer as `D-NN` entries, edit the
parked card to cite them and move it out of `blocked/` unless the answer keeps it parked, and which never rules what the answer leaves
unruled (`.claude/roles/orchestrator.md` § An answered question is ready work: the acts, the
landing of the answer, a delegating answer). The report lists such files by arm `[t]`
([`drift-report.md`](drift-report.md) § 6).
*Why:* an answer nothing is woken to act on leaves its card parked in a column no session reads, with
the principal's decision in a file nobody opens.

## 5a. THE QUESTION FILE'S FORMAT, AND HOW AN ANSWER IS READ

This section is the format's one home.

- **v2** is what `ask.sh` writes into a directory channel. It carries `**Question id:** <id>` (the file's stem); the first such line is the file's id. It may list
  points under `**Points:**`, one `- **P<n>:** <text>` line each. `ask.sh` numbers them by position, and the
  reader takes each label as written, a repeated one once. With no list, it is one point, `P1`.
  `**Parks card:** <ID> (P<n>)` parks a card on one point, and without `(P<n>)` on every point; a card on several lines
  parks on their union. Parks lines stand above `**Question:**`: one below it is the question's text. Below
  `**To answer:**` stands the answer block that `ask.sh` writes, `**Answer (<YYYY-MM-DD>, <who>) to <id>:**`,
  then one `P<n>: <yes | no | your words>` line per point. The principal edits that block and nothing else. A block
  appended below it without the id is no answer and reads open; the file's own `**To answer:**` line and the gate's
  `Next:` both say so.
- **v1** is a file with no `**Question id:**` line of its own (below): one point, `P1`, unless it lists `**Points:**`. Its answer is the block the
  principal adds below `**To answer:**`. For whether it holds one, in the report and at the landing, an unclosed or placeholder block counts as an answer (a `ruling` row still needs a closed one with text). Every file `ask.sh` wrote before v2 is v1 and reads as it did, and a
  one-file channel stays v1 (`ask-points-need-directory`), since its questions share one file.
- **Migration.** `ask.sh --split <file>` writes each `# Question from` block of a one-file channel, or of a file
  holding several questions, to a file of its own (v1, unless the block carries a `**Question id:**`, which it keeps) in the declared directory channel (else `<file without .md>/`).
  It places no answer, since one at the end of a shared file follows the question asked before it, which is not
  always the one it answers: it prints each answer verbatim with the file it follows, for the principal to attach,
  and leaves the source as it is.

A file is v2 by its own `**Question id:**` line, one above its last `**To answer:**`, above its first `**Question:**` line and outside a fence opened by a ``` line at the start of a line (a `~~~` fence or an indented one is not read): a v1 file whose text quotes an id line stays v1.

The file's own `**To answer:**` line is its last one: the id and the points are read above it, and the
answer below it, from its last `**Answer` line. Anything a question quotes (an answer, a `**To answer:**`, an
id) is the question's text. A header closes at the first `**` after `**Answer`, in any form a v1 file used
(`**Answer:**`, `**Answer (<date>, <who>):**`). A v2 header must name the file's id: one with no `to <id>` is
no answer to this question. A point's line is `P<n>: <text>`, so a bolded `**P1:** yes` sits on no point's line.
Each point reads as one of these states:

| State | When |
|---|---|
| `answered` | the point's line holds text that is not blank or a placeholder; in a one-point question, any such text in the block |
| `open` | no closed `**Answer` header, an unclosed one (`**Answer (pending`), a v2 header that names no id, or the point's line blank or still the skeleton's placeholder |
| `ambiguous` | a question of two or more points, and the block holds text on no `P<n>:` line of the question (a bare `yes`, or a `P<n>` it does not list), for each point not answered on its own line |
| `wrong-id` | the header's `to <id>` is not the file's own id (a block pasted from another question), for every point |

A placeholder is a text that opens with `<` and a lower-case letter and ends with `>` (so `<yes> do it, not <no>` is one), `{{…}}`, underscores alone, `tbd` or `[fill in…]`, the last two in any case.

*Why:* placement alone put every answer under the last question. A `yes` was read as ruling everything
the question asked, so an answer names its question by id and rules each point. The reader judges
structure, never meaning: a `yes` under the wrong point reads as answered.

## 6. REFERENCE IMPLEMENTATION

> One implementation, not the definition.

- `scripts/ask.sh` — KIT-CLASS: KIT. `./scripts/ask.sh --role <role> "<question>" --default
  "<text>" [--decision D-NN] [--card <ID>[:P<n>]]…`, or with `--point "<text>" --default "<text>"`
  pairs in place of the one `--default`; `./scripts/ask.sh --split <file>` migrates (§ 5a). The channel and principal come from `PROJECT.md`; the provisional
  marker's format, including the question-file pointer, is `requirements/DECISIONS.md` § The
  FOURTH state; it never fires over an entry `requirements/DECISIONS.md` § The THIRD state does
  not name WITHDRAWN.
- `scripts/lib/pm-field.sh` — reads § 5a: `kit_answer_state` per point, `kit_question_is_v2`, `kit_answer_present`, and
  `kit_pm_blank` for a blank.
