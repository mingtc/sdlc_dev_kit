<!-- KIT-CLASS: KIT — contract sheet: the unattended Stop hook. See process/EXTRACTION.md. -->
# CONTRACT — the unattended Stop hook

## 1. PURPOSE

To stop a session, launched with nobody watching, from ending its turn on a question addressed
to whoever is not there — once, mechanically, at the moment the turn is about to close, rather
than relying on a role or skill to remember to route the question through
[`ask.md`](ask.md) instead.

And to stop it from ending on a refused call. The harness answers a call its permission mode
refuses with text that tells the model to stop and let the user decide, and nobody is there to decide:
one improvised spelling then ends the whole session. The hook is the channel that sees such a
refusal after it happens (the set the harness refuses is its own and changes with its version, so the
kit cannot predict it), bar one that comes after the session's last stop and one the harness records as
user-rejected, and it tells the session what a refusal means and how to carry on.

## 2. HARD INVARIANTS

- **It judges the turn's ENDING, not its content.** The ending is the final paragraph: the last run
  of non-blank lines, with fenced code blocks and inline code spans removed. A sentence in it that
  ends on a question mark (`?`, or the full-width `？`, U+FF1F; the mark followed by closing emphasis, quotes or brackets, then
  whitespace or the end) decides the outcome; a question in an earlier paragraph, inside code, or in
  a URL's query string is not what this gate reads, and neither is a request with no question mark
  ("say so if you want it", "please confirm"). *Why:* a gate that scans the whole turn for any
  question mark blocks on every question asked and answered earlier in it; and a gate that reads only
  the last line lets through a question followed by its default on the next line, which is how a
  closing question is ordinarily written. The final-paragraph rule cannot tell a question from a
  report of one already filed or answered: that blocks once, the reason says to say so and continue,
  and the loop guard below bounds the cost to that turn.
- **The question arm fires at most once per turn.** The harness re-invokes a blocked turn's own stop
  event, and that second call must be let through, or the session is stuck re-asking itself forever.
  *Why:* a hook with no loop guard turns "catch it once" into "catch it forever." *Amended:* this
  read "it fires at most once per turn" before the denial arm existed. A refusal AFTER a block is news
  the session has not been told, so the denial arm below may block again within the turn (its guard is
  the transcript, not `stop_hook_active`). The question arm keeps the flag, and that is a known limit:
  a question ending the turn a denial-arm block re-invoked is let through, the flag being already set.
- **The denial arm blocks once per NEW refusal, never twice for the same one.** It is judged before
  the question arm's loop guard and whether or not `stop_hook_active` is true. It blocks when, and only
  when, the transcript holds a harness permission denial of this turn that is strictly later than the
  latest Stop block recorded there (any Stop hook's block counts; with no block recorded, every denial
  is new). *Why:* a session refused a second call after being told how to carry on needs telling again,
  and a session whose one refusal was already answered must not be held for it twice. The guard is
  read from the transcript, so it needs no state file and survives a restarted hook. **A guard it
  cannot read fails open:** a Stop block row with no timestamp, or `stop_hook_active` true with no Stop
  block in the transcript, allows the stop with one stderr line. *Why:* the flag proves a block happened
  that the transcript does not show where the arm looks (a harness that renamed the block's trace), and
  without the trace every stop would re-block the same refusal until the session's caps ended it.
- **What the denial arm keys on is stated, and it is a field, not prose.** A denial is a transcript
  row that records, as a field of its own, a decision to reject a call taken by the harness's own configuration, and, in the
  payload's own transcript when the payload names a turn, that turn. It is never the mark of a failed call alone, and never
  the harness's wording. A hook's deny (the role gate's, for one) is recorded as a hook's, and is not this arm's: that hook
  prints its own route. *Why:* a transcript can replay one refusal's result in several rows, so a failed-call mark counts it
  several times; a tool result can quote the field; and prose changes with the harness's version and mode. § 6 names the
  fields.
- **A dispatched leg's refusal is read from where it is written.** A leg's (subagent's) denial is not
  in the payload's `transcript_path` file: an Agent's leg writes it to
  `${transcript_path%.jsonl}/subagents/agent-*.jsonl`, a Workflow's legs to
  `${transcript_path%.jsonl}/subagents/workflows/<run>/agent-*.jsonl`, each row stamped with the
  `promptId` of the turn that dispatched the leg. The arm reads all of them and judges a leg's row by
  time alone; the loop guard's timestamp is the main transcript's. *Why:* a leg's refusal reaches the
  orchestrator only as prose in the leg's hand-back; a hook that read only the main file would never
  see it. A Workflow runs on after the turn that started it ends, so its legs' refusals are told at a
  later turn's stop, under another `prompt_id`: a hook that read only the Agent legs' files, or matched
  a leg's row on the `prompt_id`, missed every refusal a Workflow's legs met. (The shape was measured on one
  pinned harness version; a version that moves the denial row makes the arm see less, never more,
  because the key is unchanged and an absent file reads as no denial; a version that moves the Stop
  block's trace is caught by the fail-open rule above, not by this one.)
- **A denial block names the route and lists nothing else.** It says that the refusal covers that
  spelling only, never the session, however the harness words it (each call is judged on its own, a
  command the unattended profile allows still runs, and the next step's own command is not a
  workaround), except a refused Edit, Write or Read of a file, which covers the file: not to reach it with another tool,
  and, when the work needs it, to file that with `scripts/ask.sh` and park the card; not to repeat
  the refused command; to run the command the skill
  gives exactly as written, one command per call; to read files with the agent's read tool; to carry on with
  the board; and that a live run's one spelling is `./scripts/run-it.sh`, without which the run's
  command is filed for whoever owns the profile and the card parks. *Why:* the profile is the one home of what is allowed, and a second list in a reason goes
  stale; what the model needs at the moment of a refusal is permission to continue, which the harness's
  own text withholds. And a model told only that the refusal "covers that spelling" was seen to repeat
  the same spelling, be refused again and stop, so the reason says outright not to. Another read the
  harness's "Permission to use Bash has been denied" as a refusal of all of Bash, and running a different
  command as the workaround that text warns against, and stopped: the reason answers both readings.
  No rewritten spelling gets past a refused start of the service, so the reason names the live run's script
  and who owns the rest; without them a session parks its card and asks a question nobody who could widen
  the profile reads. A path rule names the file, not the spelling, so "that spelling only" would tell a
  session refused a denied file that another tool may reach it; the reason says the file is covered, and routes a card that needs the file the way
  `dev.md`'s line on a denied call does. (The profile's rules are not a boundary; the reason asks the session not to go
  round one, it does not claim nothing could.)
- **A blocked turn is told where to put the question, not merely that it was wrong to end.** The
  block names [`scripts/ask.sh`](../../scripts/ask.sh) and the working-default shape it needs.
  *Why:* a block with no instruction produces a second, differently-worded unaddressed question
  rather than a filed one.
- **It is opt-in, launched deliberately, never the default every project copies.** The unattended
  profile wires it, activated by being passed at launch, and Codex's hook file does, through `agent-message.sh`, which calls it only while `KIT_UNATTENDED` is `1`; there it judges the
  question alone, since Codex's log holds no refusal row it knows. Antigravity's stop message holds no reply, so nothing is judged.
  *Why:* the same block is wrong for an attended session — a human mid-conversation is not
  helped by having their own question bounced back at them.
- **On any payload it cannot parse, it ALLOWS.** A missing or unreadable field is read as nothing
  to judge, never as grounds to hold the session open. A transcript that is absent from the payload,
  missing or unreadable allows the denial arm and prints ONE line on stderr saying why (the question
  arm still judges the message).
  *Why:* a parsing defect must never be able to hang a session the mechanism was built to keep
  moving, and the stderr line is what tells an operator the denial arm was blind.

## 3. REFUSAL CONDITIONS

Not applicable in the usual sense — this is a Stop-event hook, not a command that refuses a call.
Its outcomes, in the order they are judged:

- The transcript holds a harness permission denial of this turn (the leg files included) strictly
  later than the latest Stop block recorded there, or no Stop block is recorded ⇒ **block**, naming
  the route round the refusal. Whether or not this is the loop-guarded re-invocation.
- A sentence in the turn's final paragraph ends on a question mark AND this is not the
  loop-guarded re-invocation ⇒ **block once**, naming `scripts/ask.sh` and the working-default
  shape.
- Anything else — a statement ending, a question only in an earlier paragraph or in code, no
  message, an unparseable payload, a refusal already answered by a block, one of an earlier turn in
  the payload's own transcript, or
  the loop-guarded re-invocation ⇒ **allow**, silently (a transcript the denial arm could not read
  adds one stderr line, never a block).

## 4. WHAT GREEN MEANS

1. A turn that ends on an unaddressed question is blocked exactly once, and the block names the
   non-blocking route.
2. The same turn's next ending — whether it files the question, states a next action, or ends on
   a statement for any other reason — is allowed; the session is never held a second time over
   the same stop event.
3. A turn whose final paragraph holds no question, or whose question sits in an earlier paragraph
   or in code, is allowed on the first try.
4. A malformed or partial payload never blocks.
5. A turn in which a call was refused (by the permission mode, a path deny rule, or any other refusal the harness writes
   with the same decision record) is blocked once for that refusal, the block says the refusal was
   that spelling only (a refused file excepted, which it covers) and how to carry on, and the next stop is allowed unless a NEW refusal came
   after the block. A refusal of a dispatched leg, an Agent's or a Workflow's, counts when it is newer
   than the last block, whichever turn dispatched the leg.
6. Rows that only replay or quote a refusal (`api-request-blob` rows, a tool result that quotes the
   field) are not refusals.

## 5. MINIMAL INTERFACE

**In:** the Stop event's payload — at minimum, the turn's last assistant message, whether this
is a loop-guarded re-invocation, and for the denial arm the `transcript_path` and the `prompt_id`;
the transcript file and its `subagents/` directory beside it, `subagents/workflows/` included.
**Out:** allow, or block with an instruction naming the route: `scripts/ask.sh` for a question, the
way round a refusal for a denial.
**Not in:** deciding whether the question was a good one, filing it, or choosing the working
default — those are the role's and `scripts/ask.sh`'s.

## 6. REFERENCE IMPLEMENTATION

> One implementation, not the definition.

- `scripts/hooks/stop-ask.sh` — KIT-CLASS: KIT. Reads the Stop event's JSON payload with POSIX
  tools (no `jq`): a small hand-written scanner reads `stop_hook_active` and
  `last_assistant_message` out of the single-line payload, tracking JSON escape sequences so an
  escaped quote inside the message is never mistaken for the string's end, and un-escaping `\n`
  before deciding which paragraph is last. The denial arm scans the transcript rows with `awk`
  (plain substring tests on the fields below and a text comparison of the ISO timestamps).
  Wired only in
  [`.claude/settings.unattended.json.example`](../../.claude/settings.unattended.json.example)'s
  `hooks.Stop`, alongside `env.KIT_UNATTENDED=1`, which `.claude/skills/start/SKILL.md` § 4 reads
  as the signal that nobody is watching.
- **The fields the denial arm reads.** One JSON object per line that holds, unescaped, `"type":"user"` and
  `"permissionDecision":{`, with `"decision":"reject"` and `"source":"config"` inside that object, and, where § 2 asks for the
  turn, `"promptId":"<the payload's prompt_id>"`. A PreToolUse hook's deny has the same decision and `"source":"hook"`. The
  `"type":"api-request-blob"` rows replay the same `is_error` tool results with no `permissionDecision`. A tool result that
  only QUOTES the field sits inside a JSON string, where its quotes are escaped, so an unescaped match cannot read it. The key
  is the object, not a `toolDenialKind`: a call a path deny rule refused (an Edit, Write or Read of a file the profile denies) is
  written with the same object and no `toolDenialKind`, and other refusals (an auto mode classifier's, a command the harness
  could not check before it ran) under other kinds. On the pinned harness's transcripts, every row that held the object's
  reject and config unescaped was a refusal row of the session or of a leg; no other row did. An accepted call's row holds the
  same object with `"decision":"accept"`, so the decision is read inside the object, never anywhere in the row.
