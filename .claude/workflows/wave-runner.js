// KIT-CLASS: KIT — the two-wave parallel runner. Everything project-specific is in CFG below.
// meta.description is what every session's skill listing shows: what the runner does, its args and where it differs
// from tranche-runner, and nothing about why it was written so. The park-QA difference is named because a claim of
// mirroring is read as total; that file disjointness is not isolation is said in the leaf brief below, where a leg reads it.
export const meta = {
  name: 'wave-runner',
  description: 'Run two waves of zero-overlap issues in parallel (args: {repo, wave1:[...], wave2:[...]}, same per-issue fields as tranche-runner plus the wave-only ones (worktreeMode, phase, restartNote), including docsPath for the direct-to-trunk lite variant). A QA leg that carries worktreeMode runs in a self-created worktree and a Dev leg on a code path in its own working copy (opts.isolation), so pairs never contend for the main checkout; the board mover and the landing script serialize via the kanban worktree lock. Prompts, schemas and provisioning mirror tranche-runner.js; the park-QA discipline mirrors it EXCEPT that a park this runner cannot verify halts the wave immediately, where tranche-runner grants one bounded fix round first. Merge-conflict bounces are possible: assign zero-overlap surfaces per pair and say them in extraDev (zero file overlap is not isolation; the leaf brief says what a leg must do about what the pair shares).',
  phases: [
    { title: 'Wave1', detail: 'first parallel pair' },
    { title: 'Wave2', detail: 'second parallel pair' },
  ],
}

// args: { repo, trunk?, remote?, gateCmd?, setupCmd?, codePaths?, goldenPaths?, secretsFile?,
//         liveRules?, driftRule?, defaultModel?, defaultEffort?, wave1: [...], wave2: [...] }
// Each issue takes tranche-runner.js's per-issue fields plus these three:
//   worktreeMode — truthy: the issue's QA leg works in a worktree it creates itself (WORKTREE_MODE, below;
//                  attended only) and never touches the main checkout. The main checkout belongs to ONE leg of a
//                  wave, so set it on every issue of the wave but one (on one leg of a pair); a wave that leaves
//                  two issues without it is refused, and so is a docsPath issue that carries it (it has no
//                  branch to review in a worktree). A Dev leg on a code path always runs in its own working
//                  copy (opts.isolation).
//   phase        — the title of the wave the issue is in ('Wave1' or 'Wave2', the meta.phases titles), or
//                  omitted; any other value (the other wave's title, a typo, null, "") is refused by name
//                  before any agent runs. The legs are provisioned under the wave's own phase either way.
//   restartNote  — optional text appended to the Dev brief's fresh-pickup line: what a restarted leg
//                  must know about what the stopped attempt left behind. Ignored on a fix round.

// issue.docsPath — as in tranche-runner.js: true for a docs/process-lite issue with no work
// branch (direct-to-trunk). Such an issue reports `landing: not_applicable`.
// issue.signoff — as in tranche-runner.js: 'not_needed' or 'recorded' keeps the QA brief's landing
// step; unset, the leg reviews and reports landing=deferred (THE SIGN-OFF GATE, below).

// The parse is guarded so a non-JSON payload is refused naming this runner, at 0 agents. The
// message names the required top-level keys only; the full shape is the `// args:` comment above.
let ARGS
try {
  ARGS = typeof args === 'string' ? JSON.parse(args) : args
} catch (e) {
  throw new Error(`wave-runner: args must be a JSON object, not prose. Got: ${String(args).slice(0, 60)}\nExpected: { repo, wave1: [...], wave2: [...] } — the full shape is the // args: comment at the top of this file, and the per-issue fields mirror tranche-runner.js\nUnderlying parse error: ${e.message}`)
}

// ---------------------------------------------------------------------------
// CFG — the only project-specific values in this file. Override any of them per
// run via args; the defaults are the kit's, not any one project's. Keep them in
// sync with the project adapter (AGENTS.md), scripts/verify.sh and KWT_REMOTE.
// ---------------------------------------------------------------------------
const CFG = {
  repo:        ARGS.repo,                                   // REQUIRED: absolute path to the main repo
  trunk:       ARGS.trunk       || 'main',
  // The runners do not read KWT_REMOTE: pass `remote` to match it on a fork.
  remote:      ARGS.remote      || 'origin',
  gateCmd:     ARGS.gateCmd     || './scripts/verify.sh',
  setupCmd:    ARGS.setupCmd    || './setup.sh',            // worktree bootstrap, if the project has one
  codePaths:   ARGS.codePaths   || 'src/**, tests/**, and the build/dependency manifest',
  // Pinned-output paths a behavior-preserving change must not move. '' skips the zero-drift
  // diff (a project with no goldens should pass ''). `??` NOT `||`: with `||`, '' restores the
  // default. The self-test asserts the `??` in both runners.
  goldenPaths: ARGS.goldenPaths ?? 'tests/fixtures tests/golden*',
  secretsFile: ARGS.secretsFile || '.env',                  // gitignored credentials file, if any
  liveRules:   ARGS.liveRules   || '',
  // The pin in prose, for a project whose pinned output is DERIVED (a count, a generated
  // manifest) and so has no goldenPaths to name. Prose, not a command: the brief must not tell
  // an agent to execute project-supplied text.
  driftRule:   ARGS.driftRule   || '',
  // Provisioning defaults for an UNTYPED leg (a typed leg takes its .claude/agents/ frontmatter pin):
  // the kit's seed; replace with your ratified ladder (process/doctrine/model-provisioning.md § B.2).
  defaultModel:  ARGS.defaultModel  || 'opus',
  defaultEffort: ARGS.defaultEffort || 'medium',
}
if (!CFG.repo) throw new Error('wave-runner: args.repo is required (absolute path to the main repo)')

// An omitted wave is refused by name: [].every() is vacuously true, so a run over zero issues
// would report success. One wave is legitimate; neither is not.
for (const k of ['wave1', 'wave2']) {
  if (ARGS[k] !== undefined && ARGS[k] !== null && !Array.isArray(ARGS[k])) {
    throw new Error('wave-runner: args.' + k + ' must be an array of issue objects when present. Got: ' + JSON.stringify(ARGS[k]))
  }
}
// THE SIGN-OFF GATE, shared with tranche-runner.js and held identical by the self-test. Net-new public
// surface is parked, never merged, in an unattended run (.claude/roles/orchestrator.md, the
// discriminator), and a runner's QA leg is unattended. So the landing step is in the QA brief only
// when the issue says so: `signoff` is 'not_needed' (an established pattern, no new public surface)
// or 'recorded' (the operator has signed the new surface off). Anything else, unset included, gets
// holdLanding() in its place: the leg still reviews, and does not merge.
const SIGNOFF = ['not_needed', 'recorded']
const landsOnPass = (issue) => SIGNOFF.includes(issue.signoff)
const heldNext = (issue) => landsOnPass(issue) ? '' : ` — held, no signoff recorded. Next: read the diff, then land it from the main repo directory with ./scripts/finish-pr.sh ${issue.id} (add --worktree <path> when a worktree holds the branch), or set signoff on this issue and run again`
function holdLanding(issue) {
  return `do NOT land it: no ./scripts/finish-pr.sh and no merge by hand. This issue records no sign-off decision (signoff is unset), and a runner QA leg never merges net-new public surface on its own PASS: park it. Leave the branch unmerged and the issue in dev_complete/, append the progress.md QA line as "verified, not landed: sign-off not recorded", and report landing=deferred. That is a SUCCESS (LAND_READY), not a failure: the operator lands it after reading the diff, or sets signoff and re-runs.`
}

// THE TIER LINE, shared with tranche-runner.js and held identical by the self-test. The run plan places each issue on
// the rigor-tier ladder (process/doctrine/rigor-tiers.md); the runner carries that into the Dev brief and invents none.
const TIERS = ['1', '2', '3']
// A tier is a number or a string naming one of TIERS: [2] or true is refused, not read through String().
const tierOk = t => (typeof t === 'number' || typeof t === 'string') && TIERS.includes(String(t))
const tierOf = issue => issue.tier === undefined ? 'not set, so run the full skill chain' : `TIER ${issue.tier}`

// A misspelled per-issue key is refused by name: `depends_on` defaults to [], so a typo
// (`depends_ons`) would otherwise run the issue solo. Derive this set from the fields this file
// reads, not from tranche-runner's (this runner also reads worktreeMode, phase, restartNote):
//   grep -oE 'issue\.[a-zA-Z_]+' .claude/workflows/wave-runner.js | sort -u | grep -v '^issue\.sh$'
const ISSUE_KEYS = new Set(['id', 'branch', 'title', 'devModel', 'devEffort', 'qaModel', 'qaEffort',
  'devAgentType', 'qaAgentType', 'gates', 'depends_on', 'extraDev', 'extraQA', 'role', 'docsPath',
  'parkable', 'worktreeMode', 'phase', 'restartNote', 'tier', 'signoff'])
// An issue with no id, title or work branch would brief a leg with the word `undefined` (a branch called
// undefined, a board move for an issue of that name), so each is refused by name at 0 agents. A docs-path
// issue has no work branch and is not asked for one. The twin in tranche-runner.js reads the same rule.
const needsText = v => typeof v === 'string' && v.trim() !== ''
const issueShape = (it, at) => {
  if (!it || typeof it !== 'object' || Array.isArray(it)) return [`${at} is not an object (got ${JSON.stringify(it)})`]
  const missing = ['id', 'title', ...(it.docsPath ? [] : ['branch'])].filter(k => !needsText(it[k]))
  return missing.length ? [`${needsText(it.id) ? it.id : at} has no ${missing.join(', no ')}`] : []
}
{
  const shapeBad = []
  for (const w of ['wave1', 'wave2']) (ARGS[w] ?? []).forEach((it, k) => shapeBad.push(...issueShape(it, `${w}[${k}]`)))
  if (shapeBad.length) {
    throw new Error(`wave-runner: every issue needs a non-empty string id and title, and a branch unless it is a docsPath issue: ${shapeBad.join('; ')}. Without them a leg is briefed with "undefined".`)
  }
  // The legs of one wave run in parallel, and the main checkout belongs to ONE of them: every other issue of
  // the wave works in a worktree of its own (worktreeMode). A docs-path issue has no branch to put in one.
  // worktreeMode is attended only, so an unattended run sends its issues through tranche-runner.js, serially.
  const shared = []
  for (const w of ['wave1', 'wave2']) {
    const list = ARGS[w] ?? []
    for (const it of list) if (it.docsPath && it.worktreeMode) shared.push(`${w}:${it.id} is both docsPath and worktreeMode, and a docs issue has no branch to review in a worktree`)
    const inMain = list.filter(it => !it.worktreeMode)
    if (inMain.length > 1) shared.push(`${w} puts ${inMain.length} issues in the main checkout (${inMain.map(it => it.id).join(', ')})`)
  }
  if (shared.length) {
    throw new Error(`wave-runner: ${shared.join('; ')}. A wave's legs run in parallel and the main checkout belongs to one of them: set worktreeMode on every other code issue of the wave (attended only); a docsPath issue cannot take worktreeMode, so a wave holds at most one docsPath issue, beside worktreeMode code issues; or run the issues serially with tranche-runner.js.`)
  }
  const strays = []
  for (const w of ['wave1', 'wave2']) {
    for (const it of (ARGS[w] ?? [])) {
      if (!it || typeof it !== 'object') continue
      for (const k of Object.keys(it)) if (!ISSUE_KEYS.has(k)) strays.push(`${w}:${it.id || '<no id>'}.${k}`)
    }
  }
  if (strays.length) {
    throw new Error(`wave-runner: unrecognised per-issue key(s): ${strays.join(', ')}. ` +
      `Known keys: ${[...ISSUE_KEYS].join(', ')}. A misspelled key would otherwise be silently ignored.`)
  }
  const badSignoff = []
  for (const w of ['wave1', 'wave2']) for (const it of (ARGS[w] ?? [])) {
    if (it && typeof it === 'object' && it.signoff !== undefined && !SIGNOFF.includes(it.signoff)) badSignoff.push(`${w}:${it.id || '<no id>'}.signoff=${JSON.stringify(it.signoff)}`)
  }
  if (badSignoff.length) throw new Error(`wave-runner: signoff must be ${SIGNOFF.join(' or ')}, or omitted (which holds the landing): ${badSignoff.join(', ')}`)
  const badTier = []
  for (const w of ['wave1', 'wave2']) for (const it of (ARGS[w] ?? [])) {
    if (it && typeof it === 'object' && it.tier !== undefined && !tierOk(it.tier)) badTier.push(`${w}:${it.id || '<no id>'}.tier=${JSON.stringify(it.tier)}`)
  }
  if (badTier.length) throw new Error(`wave-runner: tier must be ${TIERS.join(', ')}, or omitted: ${badTier.join(', ')}`)
}

if ((ARGS.wave1 ?? []).length === 0 && (ARGS.wave2 ?? []).length === 0) {
  throw new Error('wave-runner: at least one of args.wave1 / args.wave2 must be a NON-EMPTY array of issue objects — a run over zero issues would otherwise report a clean success. Expected: { repo, wave1: [{id, branch, ...}], wave2: [...] }')
}

const DEFAULT_MODEL = CFG.defaultModel
const DEFAULT_EFFORT = CFG.defaultEffort
// See tranche-runner.js for why an untyped leg's omitted effort must resolve to a real value, and
// why a typed leg sends only what the issue names.
// isolate: a Dev leg on a code path runs in its own working copy (opts.isolation), so plain git runs there
// under the unattended profile, which allows no `cd <dir> &&` or `git -C <dir>` (orchestrate/SKILL.md § Step 3).
function provision(label, phase, model, effort, agentType, schema, isolate) {
  const opts = { label, phase, schema }
  if (isolate) opts.isolation = 'worktree'
  if (agentType) opts.agentType = agentType
  if (model || !agentType) opts.model = model || DEFAULT_MODEL
  if (effort || !agentType) opts.effort = effort || DEFAULT_EFFORT
  return opts
}

// agent() throws for run-level reasons (budget ceiling, refused call): those are LEG_ABORTED. A
// throw from the runner's own code is a bug and must stay loud. leg() marks what it rethrows with
// the leg's label, and the catch sites act only on marked errors.
const LEG_THREW = 'legThrew'
async function leg(prompt, opts) {
  let reply
  try {
    reply = await agent(prompt, opts)
  } catch (e) {
    const err = e instanceof Error ? e : new Error(String(e))
    err[LEG_THREW] = (opts && opts.label) || 'unlabelled leg'
    throw err
  }
  // OUTSIDE the try on purpose: recordLeg is the runner's own code, and a bug in it must fail the
  // run loudly — inside the try it would be marked as a leg throw and filed LEG_ABORTED.
  recordLeg(opts && opts.label, reply)
  return reply
}

// Every record the runner returns carries each leg's free text as `leg_notes`, on EVERY outcome,
// a success included: one entry per leg that replied, in call order, { leg: <label prefix>,
// ...the non-empty LEG_TEXT fields }. process/MANUAL.md § The RUN-OUTCOME vocabulary.
const LEG_TEXT = ['summary', 'deviations', 'notes', 'premise_refuted', 'precondition_failure']
// The typed claims ride with the text, so a leg's OBSERVED / INFERRED / NOT CHECKED reach the report.
const LEG_LISTS = ['observed', 'inferred', 'not_checked']
const legTrail = Object.create(null)   // no prototype: an issue id like `constructor` must not collide
function recordLeg(label, reply) {
  if (!label || !reply || typeof reply !== 'object') return
  const at = String(label).indexOf(':')
  if (at < 0) return
  const entry = { leg: String(label).slice(0, at) }
  for (const k of LEG_TEXT) if (typeof reply[k] === 'string' && reply[k].trim() !== '') entry[k] = reply[k]
  for (const k of LEG_LISTS) if (Array.isArray(reply[k]) && reply[k].length) entry[k] = reply[k]
  if (Object.keys(entry).length > 1) (legTrail[String(label).slice(at + 1)] ||= []).push(entry)
}
const legNotes = id => (legTrail[id] || []).slice()

// Own COMMON lines (the rest must match tranche-runner.js): 'Repository (' '- Board moves' '- A PARALLEL' '- FILE DISJOINTNESS'
const COMMON = `
Repository (the main repo, absolute path): ${CFG.repo}
Trunk branch: ${CFG.trunk}

HARD CAP — YOU ARE A LEAF WORKER: do NOT spawn subagents, and do not run workflows. Do all of
this work yourself, in this context. Fan-out is the coordinator's decision, never yours.

Ground rules (non-negotiable):
- Read AGENTS.md first, then your role doc and the issue file; of PROJECT.md only "## Stack & run commands" and "## Quality bar" (QA also "### The binding gate").
- QUOTA-LEAN: targeted reads only; NEVER Read an image (unless the card opts in) or a binary file and never screenshot (verify an artifact by hash / size / listing; QA cites an artifact row by path plus blob sha); no full-suite or repeated-build runs beyond the gates named below.
- OUTPUT LENGTH: lead with the outcome; final report <= ~30 lines; commit subjects compact; Activity and progress.md notes carry evidence POINTERS, not pasted output.
- REPORT CONTRACT (process/MANUAL.md § The leg-report contract): type every claim in the structured result — observed (a command with its output, or a path, a line and a verbatim quote of that line), inferred (with what you concluded it from), not_checked (what you did not check). A claim you did not see yourself is not observed. You dispatch nothing, so children is none.
- No AI co-author trailers in commits. Never commit a secrets file. Role-prefixed commit subjects.
- Declare no hat: the seat's .kit/session-role covers this leg; never write that file.
- ZERO-DRIFT discipline unless the issue explicitly consents otherwise: NO change to the project's pinned output. Any golden/snapshot/fixture diff caused by your change is a bug in your change, not a fixture to update.
- Board moves only via ./scripts/move-issue.sh, invoked FROM THE MAIN REPO DIR — the scripts commit+push via the kanban worktree and never touch any checkout's branch state.
- A PARALLEL leg is working the same repo on a DIFFERENT issue with ZERO file overlap with yours. If you find yourself needing to edit a file the other leg owns (its issue names its surfaces), STOP and return blocked with the evidence.
- FILE DISJOINTNESS IS NOT ISOLATION, and do not read the line above as if it were. These are SHARED and cannot be assigned to an issue: HEAD · the current branch of the shared checkout · the git index · a gitignored build or cache tree · the next free id in any sequence. A peer can move HEAD, switch the branch under you, stage into the index, write the build tree, or take the id you were about to mint — with zero file overlap the whole time. So: work only in the checkout your brief gives you — a WORKTREE MODE leg never runs git checkout or git switch in the main checkout, which is the other leg's — never git-add a path you do not own, re-read anything you derived from HEAD after any pause, and treat a minted id as taken only once it is committed.${CFG.liveRules ? `
- ${CFG.liveRules}` : ''}
`

const WORKTREE_MODE = `
WORKTREE MODE (a QA leg, attended only: the unattended profile refuses git aimed at another directory, so an
unattended run sends its issues through tranche-runner.js, one at a time) — the main checkout belongs to the parallel leg:
- Create your own worktree for ALL review work: from the main repo dir run
  git worktree add /tmp/wt-qa-<issue-id> <the-branch-under-review>.
- Work entirely inside that worktree. Bootstrap its dependencies there — a fresh worktree does
  NOT share the main checkout's installed environment: run ${CFG.setupCmd} (or the project's
  declared setup command) inside the worktree. If your gates need credentials, copy the main
  repo's ${CFG.secretsFile} into the worktree (gitignored; never commit it).
- Run the gates from the worktree, using the worktree's own environment.
- Board moves and the landing run from the MAIN repo dir. Land with --worktree, or the
  landing detaches the main checkout under the other leg.
- On completion (or any stop): git worktree remove --force your worktree, from the main repo
  dir. Leave nothing mounted.
`

// THE LEG-REPORT CONTRACT IS PROJECTED, NEVER RE-STATED. Authoring site: process/MANUAL.md § The
// leg-report contract. Each schema below carries its four fields (observed, inferred, not_checked,
// children) and the helpers read them. An observed claim is well-formed when it carries its proof,
// a command with its output or a path, a line and a verbatim quote; this checks the shape, and the
// landing gate resolves the quote. `settled` is a leg that is not waiting on a child.
const CHILDREN = ['none', 'all_returned']
const filled = s => typeof s === 'string' && s.trim() !== ''
const observedClaim = o => !!o && typeof o === 'object' && filled(o.claim) &&
  ((filled(o.command) && filled(o.output)) || (filled(o.path) && Number.isInteger(o.line) && o.line > 0 && filled(o.quote)))
const hasObserved = r => !!r && Array.isArray(r.observed) && r.observed.some(observedClaim)
const settled = r => !!r && CHILDREN.includes(r.children)

const DEV_SCHEMA = {
  type: 'object',
  properties: {
    status: { enum: ['dev_complete', 'blocked'] },
    branch: { type: 'string' },
    summary: { type: 'string', description: 'what was built + key design choices' },
    test_evidence: { type: 'string', description: 'gate result line(s) actually observed' },
    deviations: { type: 'string' },
    observed: { type: 'array', description: 'Claims you SAW, each with its proof: {claim, command, output} (the command you ran and its output) or {claim, path, line, quote} (a file, a line number and a verbatim quote of that line). A claim you did not see yourself is not observed. A PASS verdict with no well-formed observed claim is filed NO_VERDICT.', items: { type: 'object', properties: { claim: { type: 'string' }, command: { type: 'string' }, output: { type: 'string' }, path: { type: 'string' }, line: { type: 'integer' }, quote: { type: 'string' } }, required: ['claim'] } },
    inferred: { type: 'array', description: 'Claims you concluded without seeing them: {claim, from}, where from names what you concluded it from. [] when none.', items: { type: 'object', properties: { claim: { type: 'string' }, from: { type: 'string' } }, required: ['claim', 'from'] } },
    not_checked: { type: 'array', description: 'What the brief or the AC asked you to check and you did not. [] when none; never leave a skipped check out to look complete.', items: { type: 'string' } },
    children: { enum: CHILDREN, description: 'none = you dispatched nothing; all_returned = you dispatched and every child has returned and its answer is in this report. There is no waiting value: a leg that dispatches waits for every child and never reports that it is awaiting one.' },
  },
  required: ['status', 'branch', 'summary', 'test_evidence', 'observed', 'inferred', 'not_checked', 'children'],
}
// ── THE VERDICT VOCABULARY IS PROJECTED, NEVER RE-ENUMERATED ─────────────────
// Authoring site: process/MANUAL.md § The Dev → QA handoff, step 6. If these disagree with that
// list, the list wins. The verdict (did the review pass) and `landing` (did the change reach the
// trunk) are separate axes: collapsing them halts runs that succeeded.
const VERDICTS = ['PASS', 'PASS_AC_CORRECTED', 'FAIL_AC', 'FAIL_REGRESSION', 'HUMAN_NEEDED']

// THE RUN-OUTCOME VOCABULARY: the runner's summary of one issue, composed from the QA verdict and
// `landing` (LANDED and LAND_READY are both PASS). It projects process/MANUAL.md § The RUN-OUTCOME
// vocabulary; the self-test holds each runner to that table and to its twin (no imports; a shared
// child workflow carries data only and was declined, so each keeps its copy). A new member must not encode a verdict the ratified table lacks.
const OUTCOME = Object.freeze({
  LANDED:                 'LANDED',                  // verdict PASS, landing landed / not_applicable
  LAND_READY:             'LAND_READY',              // verdict PASS, landing deferred — a SUCCESS
  PARKED_OK:              'PARKED_OK',               // parked AND the park verified
  PARK_UNVERIFIED:        'PARK_UNVERIFIED',         // parked, park not verifiable as written
  FAILED_AFTER_FIX_ROUND: 'FAILED_AFTER_FIX_ROUND',  // QA FAIL, and the fix round brought no PASS (a second FAIL, or the fix Dev did not complete)
  BLOCKED_DEV:            'BLOCKED_DEV',             // Dev could not proceed and the issue is not parkable
  HUMAN_NEEDED:           'HUMAN_NEEDED',            // a QA leg returned HUMAN_NEEDED — a question to a human: parks the issue, spends no fix round, NOT a FAIL
  NO_VERDICT:             'NO_VERDICT',              // a QA leg formed no ratified verdict — a precondition failure, NOT a FAIL
  LEG_ABORTED:            'LEG_ABORTED',             // a leg's agent() THREW (budget ceiling, refused call) — state unknown, NOT a FAIL
})
const LANDING = ['landed', 'deferred', 'not_applicable']
// A verdict that means the review passed. PASS_AC_CORRECTED is one: MANUAL step 6.
const isPass = v => v === 'PASS' || v === 'PASS_AC_CORRECTED'
// A verdict at all: one of the ratified tokens. Anything else, or nothing, is no verdict (MANUAL
// step 6's precondition failure): neither pass nor FAIL, for the issue and the park review alike.
const isVerdict = v => VERDICTS.includes(v)
// A verdict FORMED: a ratified token AND no precondition_failure; a token sent beside a reported
// precondition failure is not a verdict. Only a NON-EMPTY string counts: models often fill an
// optional string with "".
const preconditionFailed = r => !!r && typeof r.precondition_failure === 'string' && r.precondition_failure.trim() !== ''
// A PASS is promoted only when an OBSERVED claim backs it, and a leg still waiting on a child has
// reported nothing: either way no verdict was formed (process/MANUAL.md § The leg-report contract).
const formedVerdict = r => !!r && settled(r) && !preconditionFailed(r) && isVerdict(r.verdict) && !(isPass(r.verdict) && !hasObserved(r))
// Why a review leg formed no verdict, for the log and the record.
function noVerdictWhy(r) {
  if (!r) return 'the review leg returned no ratified verdict'
  if (!settled(r)) return 'the review leg ended waiting on a child instead of reporting'
  if (preconditionFailed(r)) return `the reviewer reported a precondition failure (${r.precondition_failure.trim()})`
  if (isPass(r.verdict) && !hasObserved(r)) return 'the reviewer reported a PASS with no OBSERVED claim behind it'
  return 'the review leg returned no ratified verdict'
}
// A Dev leg that returned no DEV_SCHEMA status produced nothing, and its tree state is unknown:
// LEG_ABORTED, not BLOCKED_DEV (a status Dev reports).
const devAnswered = d => !!d && settled(d) && DEV_SCHEMA.properties.status.enum.includes(d.status)

const QA_SCHEMA = {
  type: 'object',
  properties: {
    verdict: { enum: VERDICTS },
    // `verdict` is not required: on a precondition failure (MANUAL step 6) the reviewer sends
    // precondition_failure instead, filed as NO_VERDICT. A separate field keeps VERDICTS at the
    // ratified tokens.
    precondition_failure: { type: 'string', description: 'OPTIONAL. Set ONLY when no verdict can be formed (MANUAL step 6): a gate that could not run, or an AC naming a gate this tree does not hold. Name it. When set, omit verdict and send landing=not_applicable; the run files it as NO_VERDICT, never as a failure. Otherwise OMIT this field — never an empty string, and never a filler such as "N/A" or "none": ANY non-empty value halts the run.' },
    landing: { enum: LANDING, description: 'landed = the landing script completed; deferred = verified but deliberately not landed (blocked-push regime) — a SUCCESS, not a failure; not_applicable = there was nothing to land (docs path)' },
    // The landing's own post-merge reading, copied from its machine line: FAIL halts the run (the pause law), the rest do not.
    post_merge_gate: { enum: ['PASS', 'FAIL', 'UNRUNNABLE', 'STUB'], description: 'OPTIONAL. Send only with landing=landed: the word of the POST_MERGE_GATE: line ./scripts/finish-pr.sh printed, as printed. Omit it otherwise.' },
    // A third axis, neither verdict nor landing: the issue's own premise, refuted by what it
    // measured. Omit it when the premise stood; an empty string claims a refutation and names none.
    premise_refuted: { type: 'string', description: 'OPTIONAL. Omit unless the stated premise OF THIS ISSUE was refuted by what this work measured. When present: what the issue assumed, what was measured instead, and where that measurement is recorded. A PASS/landed issue can carry this and it is not a defect — it is the run learning something.' },
    ac_walk: { type: 'string', description: 'per-AC PASS/FAIL with concrete evidence' },
    unmet_ac: { type: 'array', items: { type: 'string' } },
    gate_evidence: { type: 'string', description: 'gate-runner + binding gate outputs observed' },
    notes: { type: 'string' },
    observed: { type: 'array', description: 'Claims you SAW, each with its proof: {claim, command, output} (the command you ran and its output) or {claim, path, line, quote} (a file, a line number and a verbatim quote of that line). A claim you did not see yourself is not observed. A PASS verdict with no well-formed observed claim is filed NO_VERDICT.', items: { type: 'object', properties: { claim: { type: 'string' }, command: { type: 'string' }, output: { type: 'string' }, path: { type: 'string' }, line: { type: 'integer' }, quote: { type: 'string' } }, required: ['claim'] } },
    inferred: { type: 'array', description: 'Claims you concluded without seeing them: {claim, from}, where from names what you concluded it from. [] when none.', items: { type: 'object', properties: { claim: { type: 'string' }, from: { type: 'string' } }, required: ['claim', 'from'] } },
    not_checked: { type: 'array', description: 'What the brief or the AC asked you to check and you did not. [] when none; never leave a skipped check out to look complete.', items: { type: 'string' } },
    children: { enum: CHILDREN, description: 'none = you dispatched nothing; all_returned = you dispatched and every child has returned and its answer is in this report. There is no waiting value: a leg that dispatches waits for every child and never reports that it is awaiting one.' },
  },
  required: ['landing', 'ac_walk', 'gate_evidence', 'observed', 'inferred', 'not_checked', 'children'],
}
const PARK_SCHEMA = {
  type: 'object',
  properties: {
    verdict: { enum: VERDICTS },
    // `verdict` is not required: on a precondition failure (MANUAL step 6) the reviewer sends
    // precondition_failure instead, filed as NO_VERDICT. A separate field keeps VERDICTS at the
    // ratified tokens.
    precondition_failure: { type: 'string', description: 'OPTIONAL. Set ONLY when no verdict can be formed (MANUAL step 6): a gate that could not run, or an AC naming a gate this tree does not hold. Name it. When set, omit verdict and send landing=not_applicable; the run files it as NO_VERDICT, never as a failure. Otherwise OMIT this field — never an empty string, and never a filler such as "N/A" or "none": ANY non-empty value halts the run.' },
    // A park lands nothing, so `not_applicable` is the true value.
    landing: { enum: LANDING, description: 'ALWAYS not_applicable for a park — nothing is merged and the issue stays in blocked/' },
    // `park_walk` / `unmet`, matching tranche-runner.js: a park review is not an AC walk.
    park_walk: { type: 'string', description: 'per-check PASS/FAIL with concrete evidence: issue sits in blocked/; findings/verdict evidence-backed and honestly scoped; no half-landed residue (clean tree, no stray branch, board move committed); no claim contradicted by the tree' },
    unmet: { type: 'array', items: { type: 'string' }, description: 'what makes the park unverifiable — the fix-round brief' },
    gate_evidence: { type: 'string', description: 'gate runner / check-board.sh / git state observed' },
    notes: { type: 'string' },
    observed: { type: 'array', description: 'Claims you SAW, each with its proof: {claim, command, output} (the command you ran and its output) or {claim, path, line, quote} (a file, a line number and a verbatim quote of that line). A claim you did not see yourself is not observed. A PASS verdict with no well-formed observed claim is filed NO_VERDICT.', items: { type: 'object', properties: { claim: { type: 'string' }, command: { type: 'string' }, output: { type: 'string' }, path: { type: 'string' }, line: { type: 'integer' }, quote: { type: 'string' } }, required: ['claim'] } },
    inferred: { type: 'array', description: 'Claims you concluded without seeing them: {claim, from}, where from names what you concluded it from. [] when none.', items: { type: 'object', properties: { claim: { type: 'string' }, from: { type: 'string' } }, required: ['claim', 'from'] } },
    not_checked: { type: 'array', description: 'What the brief or the AC asked you to check and you did not. [] when none; never leave a skipped check out to look complete.', items: { type: 'string' } },
    children: { enum: CHILDREN, description: 'none = you dispatched nothing; all_returned = you dispatched and every child has returned and its answer is in this report. There is no waiting value: a leg that dispatches waits for every child and never reports that it is awaiting one.' },
  },
  required: ['landing', 'park_walk', 'gate_evidence', 'observed', 'inferred', 'not_checked', 'children'],
}

// An absent field interpolates as "undefined", which reads as an instruction. Where there is no
// binding gate, say so.
function gatesOf(issue) {
  return issue.gates ? String(issue.gates) : 'none declared for this issue — the suite alone is the bar here'
}

function devPrompt(issue, fixNotes) {
  // Optional fields are defaulted, never assumed — `.length` on an absent
  // `depends_on` throws and takes the whole wave down at its first issue.
  const deps = Array.isArray(issue.depends_on) ? issue.depends_on : []
  const chain = deps.length
    ? `DEPENDENCY CHAIN — VERIFY FIRST: this issue depends on ${deps.join(', ')} being LANDED on ${CFG.trunk}. Before any work: git log --oneline --grep to confirm each predecessor's "→ qa_complete" landing commit exists on ${CFG.trunk} AND its issue file sits in progress/qa_complete/ or progress/done/. If any link is missing, STOP: return status=blocked with the evidence.`
    : ''
  const restart = issue.restartNote || ''
  const wt = ''   // a Dev leg on a code path already runs in its own working copy (provision's isolate)
  // `role` is read here, as in tranche-runner's devPrompt. It drives the hat, the role doc, the
  // board moves and the docs-path commit prefix.
  const role = issue.role || 'Dev'
  const roleDoc = role === 'Refactorer' ? '.claude/roles/refactorer.md' : '.claude/roles/dev.md'
  const workMode = issue.docsPath
    ? `DOCS/PROCESS PATH (direct to trunk, per AGENTS.md: this issue touches NONE of ${CFG.codePaths}): there is NO work branch. Work directly on a fresh-pulled ${CFG.trunk}; commit each logical change straight to ${CFG.trunk} with a [${role}]-prefixed subject and push. If you need a code path, STOP and return blocked: mis-scoped.`
    : `CODE PATH: in your own working copy, git switch --no-track -c ${issue.branch} ${CFG.remote}/${CFG.trunk}; work, commit and push there; last, git switch --detach (it frees the branch for QA).`
  const resume = fixNotes
    ? `THIS IS A FIX ROUND: QA bounced the issue back to in_progress with these unmet AC / notes — address exactly these${issue.docsPath ? ` (docs path: continue direct on ${CFG.trunk})` : ` on the SAME branch (git switch ${issue.branch}, do not recreate it; last, git switch --detach)`}:\n${fixNotes}`
    : `Fresh pickup: if the issue file is still in progress/todo/, move it todo → in_progress via ./scripts/move-issue.sh ${issue.id} in_progress --role ${role} --note "picked up"; if a stopped earlier attempt already moved it, skip the move. ${workMode}${restart}`
  return `Wear the **${role} hat** per ${roleDoc} for issue ${issue.id} (${issue.title}).
${COMMON}${wt}
${chain}
${resume}
Requirements:
- Tier: ${tierOf(issue)}. TIER 1 skips brainstorming and writing-plans.
- TDD for code; none for a docs-only diff. A diff touching a path CODE_GLOBS or TEST_GLOBS declares is code: failing test first. Each AC needs an evidence pointer.
- ${CFG.gateCmd} green before handoff; paste the observed result line into test_evidence.
- Every AC has a passing test, or a documented justification in progress.md for why it cannot be automated. For an AC whose deliverable is prose describing code behaviour, being a description is NOT that justification: each behavioural claim needs a test or a file:line QA can check it against.
- ${issue.docsPath ? `Ensure all commits are pushed to ${CFG.trunk}. THEN the board move:` : 'Push the work branch. THEN the board move:'} ./scripts/move-issue.sh ${issue.id} dev_complete --role ${role} --note "..." — the dev_complete move IS part of done-ness.
- Append your session summary to progress.md per your role doc.
${issue.extraDev || ''}
Return the structured result only.`
}

// The zero-drift check is an unnumbered continuation of the gates step, deliberately: it is
// conditional, and a conditional item in a hand-numbered list skips a number when absent.
function qaPrompt(issue) {
  const wt = issue.worktreeMode ? WORKTREE_MODE : ''
  // The path form wins where it applies (golden FILES); driftRule is the fallback for a derived
  // pin. A project may have both.
  const driftStep = issue.docsPath
    ? ''
    : CFG.goldenPaths
      ? `\n   ZERO-DRIFT check (a binding gate for this issue, not a separate step): git diff ${CFG.trunk}...${issue.branch} -- ${CFG.goldenPaths} must show no output changes; byte-drift in pinned output → FAIL. REPORT THE PATHS THIS ACTUALLY MATCHED in gate_evidence. If it matched NOTHING, say so loudly and treat the zero-drift step as NOT RUN — an empty match means this project's pinned output does not live at '${CFG.goldenPaths}', and a diff over nothing reads exactly like a clean diff.`
      : CFG.driftRule
        ? `\n   ZERO-DRIFT check (a binding gate for this issue, not a separate step) — this project's pinned output is DERIVED, not stored, so it is stated in words rather than as paths: ${CFG.driftRule}\n   Check it on BOTH sides of the change and report what you observed, not that you checked.`
        : ''
  return `Wear the **QA hat** per .claude/roles/qa.md for issue ${issue.id} (${issue.title}). You are the fresh-eyes reviewer; judge only the AC and the gates.
${COMMON}${wt}
Procedure (the Dev → QA boundary, code-work flavor):
1. Read the issue file in progress/dev_complete/ (its AC is the contract) and the linked PRD story.
2. ${issue.docsPath ? `DOCS PATH: there is NO branch — the work is already committed direct on ${CFG.trunk}. git pull and review the role-prefixed commits cited in the issue Activity/handoff.` : `Check out the branch ${issue.branch}${issue.worktreeMode ? ' in YOUR OWN worktree (see WORKTREE MODE)' : ' (git fetch, then git switch)'}.`}
3. Run ${CFG.gateCmd} — anything red that is not pre-existing on ${CFG.trunk} → FAIL outright. This step is UNCONDITIONAL: a docs-path issue has no branch, and it still has a gate.
4. Walk the AC line by line; record PASS/FAIL per bullet with concrete evidence. An AC whose deliverable is prose describing code behaviour is graded claim by claim: each behavioural claim tied to a falsifier the suite resolves (name the test) or checked by you at a named file:line. A claim you cannot tie to a test or locate at a file:line leaves the bullet unmet — FAIL_AC, naming the claim; "it is a description" does not excuse it (.claude/roles/qa.md step 4). Record the walk in the card's ## QA Verdict table, one row per AC id plus the shadow-check row (qa.md step 4): both the board move to qa_complete and the landing refuse without it.
5. Binding cross-cut gates for this issue: ${gatesOf(issue)}. A green suite alone is NOT a PASS where a binding gate applies.${driftStep}
6. Verdict — the ratified tokens, from process/MANUAL.md § The Dev → QA handoff step 6, which is their one authoring site: PASS · PASS_AC_CORRECTED (the implementation is right and the AC's own illustration was wrong; correct it with the issue — only when you checked the fact yourself against a citable source; the amendment carries the corrected illustration AND its source) · FAIL_AC · FAIL_REGRESSION · HUMAN_NEEDED (you cannot decide whether an AC is met: write the question with ask.sh and cite it as the row's artifact; it parks for a human and this is never filed as a FAIL). Report the verdict and the landing SEPARATELY: they are two facts.
   On a pass (all AC + gates, and at least one OBSERVED claim in observed — a PASS reported with none is filed NO_VERDICT) → ${issue.docsPath ? `close it — ./scripts/move-issue.sh ${issue.id} qa_complete --role QA --note "<verdict summary>", then set landing=not_applicable: a docs path has NOTHING to land, which is a true statement rather than a workaround.` : !landsOnPass(issue) ? holdLanding(issue) : `land via ./scripts/finish-pr.sh ${issue.id}${issue.worktreeMode ? ` --worktree /tmp/wt-qa-${issue.id}` : ''} FROM THE MAIN REPO DIR, then set landing=landed only if that script COMPLETED, and copy its POST_MERGE_GATE: word into post_merge_gate. If you verified the change but deliberately did not land it — a blocked-push regime, a held trunk — that is landing=deferred, and it is a SUCCESS: report it and do not downgrade the verdict to make it look like one.`}
   Append the progress.md QA line. On a fail → ./scripts/move-issue.sh ${issue.id} in_progress --role QA --note "<unmet AC>" and return FAIL_AC (an AC bullet is unmet) or FAIL_REGRESSION (a previously-green test broke, at any severity; or behaviour the suite does not cover broke at Blocker/Critical severity — a Major/Minor one there is filed and does not fail the review). Do NOT fix code yourself.
   If ${CFG.gateCmd} reports a gate that COULD NOT RUN — or an AC names a gate this tree does not hold — you have no evidence about the implementation and therefore no verdict to issue: stop, set precondition_failure to name it, OMIT verdict, and send landing=not_applicable. Do not spend FAIL_AC or FAIL_REGRESSION on it — both assert something false about the code.
${issue.extraQA || ''}
Return the structured result only.`
}

// QA's gate step is unconditional, as in tranche-runner: a docs-path issue has no branch and still
// has a gate. A difference between the twins' briefs needs its reason written beside it.
//
// Maintainer notes go in `//` comments, never inside a prompt literal: the agent reads the literal
// as instructions, and a backtick in it ends the literal.
// THE PARK WALK AND ITS VERDICTS, shared with tranche-runner.js and held identical by the self-test.
function parkWalk(issue) {
  return `NOT in scope: whether parking was the right call, or whether the work should be re-planned — that is the PM's decision, and a park you dislike but which is honest is a PASS.
Walk these, each with concrete evidence (file:line, a command + its result line):
1. **Placement** — the issue file sits in progress/blocked/ and its Activity log records the move (./scripts/check-board.sh clean; the move-issue.sh commit exists on ${CFG.trunk}).
2. **Findings** — the write-up's verdict is evidence-backed and honestly scoped: every load-bearing claim is reproducible (re-run the cheap ones yourself), and what is UNMET is stated as unmet rather than smoothed over. A park that overclaims is a FAIL.
3. **Residue** — nothing half-landed: git status clean, no stray branch left behind${issue.docsPath ? '' : ` (${issue.branch} must not exist unmerged unless the write-up says why)`}, no partial edit to a code path that the park does not own.
4. **Contradiction** — nothing the park claims is contradicted by the tree as it stands.
5. **Gates** — ${CFG.gateCmd} green (nothing should have moved), and this issue's binding gates where they apply: ${gatesOf(issue)}.
Verdict:
- **PASS** — the park is true, and at least one OBSERVED claim in observed shows it (a PASS reported with none is filed NO_VERDICT). Leave the issue in blocked/ (do NOT move it, do NOT land anything). Append the progress.md QA line recording the park review. Set landing=not_applicable — a park lands nothing, so that is simply the true value, not an exception you are being granted.
- **NO VERDICT** — a check you must run COULD NOT RUN: set precondition_failure to name it and omit verdict. That is not a FAIL, and the park is not judged.
- **A FAILING VERDICT** — ${VERDICTS.filter(v => v.startsWith('FAIL')).join(' or ')}. The park is not verifiable as written. Move the issue back: ./scripts/move-issue.sh ${issue.id} in_progress --role QA --note "<what makes the park unverifiable>", and return the unmet list. Do NOT fix it yourself, and do NOT re-park it yourself.`
}

// Beside naming the wave, this differs from tranche-runner's park brief only in having no fix-round
// line: this runner grants none, and an unverified park halts the wave (meta.description).
function parkPrompt(issue) {
  return `Wear the **QA hat** per .claude/roles/qa.md for issue ${issue.id} (${issue.title}). Dev PARKED this issue: it returned status=blocked and moved the issue to progress/blocked/ with a findings write-up. You are the fresh-eyes reviewer of THE PARK ITSELF.
${COMMON}
A park is a CLOSE, and every close in this wave is reviewed. Your question is narrow: **is the park TRUE?**
${parkWalk(issue)}
${issue.extraQA || ''}
Return the structured result only.`
}

const results = []
// A Dev leg that returned nothing: named, never re-labelled as a status Dev did not report. The wave loop
// below logs every LEG_ABORTED record, this one included, once.
function devReturnedNothing(issue, label, dev) {
  const error = `${label}:${issue.id}: the Dev leg returned nothing`
  return { id: issue.id, outcome: OUTCOME.LEG_ABORTED, error, dev }
}
async function runIssue(issue, wavePhase) {
  log(`${issue.id}: Dev starting (${issue.docsPath ? 'docs leg' : 'own working copy'})`)
  let dev = await leg(devPrompt(issue, null), provision(`dev:${issue.id}`, wavePhase, issue.devModel, issue.devEffort, issue.devAgentType, DEV_SCHEMA, !issue.docsPath))
  if (!devAnswered(dev)) return devReturnedNothing(issue, 'dev', dev)
  if (dev.status !== 'dev_complete') {
    if (issue.parkable && dev.status === 'blocked') {
      const park = await leg(parkPrompt(issue), provision(`park-qa:${issue.id}`, wavePhase, issue.qaModel, issue.qaEffort, issue.qaAgentType, PARK_SCHEMA))
      if (!formedVerdict(park)) {
        log(`${issue.id}: NO_VERDICT — park review: ${noVerdictWhy(park)}; the park is unreviewed`)
        return { id: issue.id, outcome: OUTCOME.NO_VERDICT, dev, park }
      }
      if (isPass(park.verdict)) { log(`${issue.id}: PARKED and verified`); return { id: issue.id, outcome: OUTCOME.PARKED_OK, dev, park } }
      if (park.verdict === 'HUMAN_NEEDED') { log(`${issue.id}: HUMAN_NEEDED — park review: the park awaits a human`); return { id: issue.id, outcome: OUTCOME.HUMAN_NEEDED, dev, park } }
      return { id: issue.id, outcome: OUTCOME.PARK_UNVERIFIED, dev, park }
    }
    return { id: issue.id, outcome: OUTCOME.BLOCKED_DEV, dev }
  }
  log(`${issue.id}: QA starting`)
  let qa = await leg(qaPrompt(issue), provision(`qa:${issue.id}`, wavePhase, issue.qaModel, issue.qaEffort, issue.qaAgentType, QA_SCHEMA))
  // Only a ratified FAIL spends the one bounded fix round (formedVerdict reads VERDICTS, so a new
  // token still reaches here); no verdict is NO_VERDICT, below. There is no third round: a second
  // FAIL calls for a different approach or author (process/doctrine/fix-execution.md § A.5c).
  // A HUMAN_NEEDED row is a question, not a FAIL: the issue parks and Dev is not sent to fix an AC that needs an answer.
  if (formedVerdict(qa) && qa.verdict === 'HUMAN_NEEDED') {
    log(`${issue.id}: HUMAN_NEEDED — the issue awaits a human; no fix round`)
    return { id: issue.id, outcome: OUTCOME.HUMAN_NEEDED, dev, qa }
  }
  if (formedVerdict(qa) && !isPass(qa.verdict)) {
    log(`${issue.id}: QA ${qa.verdict} — one bounded fix round`)
    const notes = `${(qa.unmet_ac || []).join('\n')}\n${qa.notes || ''}`
    dev = await leg(devPrompt(issue, notes), provision(`dev-fix:${issue.id}`, wavePhase, issue.devModel, issue.devEffort, issue.devAgentType, DEV_SCHEMA, !issue.docsPath))
    if (!devAnswered(dev)) return devReturnedNothing(issue, 'dev-fix', dev)
    if (dev.status === 'dev_complete') {
      qa = await leg(qaPrompt(issue), provision(`qa2:${issue.id}`, wavePhase, issue.qaModel, issue.qaEffort, issue.qaAgentType, QA_SCHEMA))
    }
  }
  // The halt keys on the VERDICT, never on the landing: a deferred landing is a success. No
  // verdict is not a FAIL: it is NO_VERDICT (process/MANUAL.md § The RUN-OUTCOME vocabulary), and
  // it halts because the issue is unreviewed.
  if (!formedVerdict(qa)) {
    log(`${issue.id}: NO_VERDICT — ${noVerdictWhy(qa)}; the issue is unreviewed`)
    return { id: issue.id, outcome: OUTCOME.NO_VERDICT, dev, qa }
  }
  if (qa.verdict === 'HUMAN_NEEDED') return { id: issue.id, outcome: OUTCOME.HUMAN_NEEDED, dev, qa }
  if (!isPass(qa.verdict)) {
    return { id: issue.id, outcome: OUTCOME.FAILED_AFTER_FIX_ROUND, dev, qa }
  }
  // A PASS that did not land is LAND_READY: still a success, and named as such.
  if (qa.landing === 'landed' || qa.landing === 'not_applicable') {
    log(`${issue.id}: LANDED`)
    return { id: issue.id, outcome: OUTCOME.LANDED, qa_evidence: qa.ac_walk, gates: qa.gate_evidence, post_merge_gate: qa.post_merge_gate }
  }
  log(`${issue.id}: LAND_READY (verified; landing deferred)${heldNext(issue)}`)
  return { id: issue.id, outcome: OUTCOME.LAND_READY, qa_evidence: qa.ac_walk, gates: qa.gate_evidence }
}

// The wave success predicate, in one place. LAND_READY does not halt (the halt keys on the
// verdict). One outcome per dispatched issue, or the wave is not ok: every() is true of [].
const waveOk = (rs, dispatched) => rs.length === dispatched && rs.every(r => r.outcome === OUTCOME.LANDED || r.outcome === OUTCOME.LAND_READY || r.outcome === OUTCOME.PARKED_OK)

// THE PAUSE LAW'S SPLIT (.claude/roles/orchestrator.md § The pause law). NO_VERDICT, LEG_ABORTED and
// PARK_UNVERIFIED halt the run at the end of their wave: the state is unknown or unreviewed, which is
// not a failure to park. HUMAN_NEEDED, FAILED_AFTER_FIX_ROUND and BLOCKED_DEV park the issue and the
// run goes on to the next wave, halting only when no issue left in a later wave can move. `stopped`
// holds every issue that parked or was skipped behind a parked one; an issue whose `depends_on`
// names one cannot move, and is skipped by name.
const HALTING = [OUTCOME.NO_VERDICT, OUTCOME.LEG_ABORTED, OUTCOME.PARK_UNVERIFIED]
const stopped = new Set()
const waitingOn = (issue) => (Array.isArray(issue.depends_on) ? issue.depends_on : []).filter(id => stopped.has(id))

// The waves are a table: a new wave is one row here plus its meta.phases entry (the harness reads
// meta.phases before this code runs). Both phases are announced even when a wave is empty, because
// meta.phases declares both.
const WAVES = [
  { phase: 'Wave1', halt: 'wave1', issues: ARGS.wave1 ?? [] },
  { phase: 'Wave2', halt: 'wave2', issues: ARGS.wave2 ?? [] },
]
// An issue's legs are provisioned under the phase of the wave it sits in (runIssue's second argument), so an
// issue's own `phase` is optional and, given, must be that wave's title: a value naming the other wave or a
// title meta.phases does not declare would file the legs under the wrong group.
{
  const wrongPhase = []
  for (const w of WAVES) for (const it of w.issues) {
    if (it && typeof it === 'object' && it.phase !== undefined && it.phase !== w.phase) wrongPhase.push(`${w.halt}:${it.id || '<no id>'}.phase=${JSON.stringify(it.phase)}`)
  }
  if (wrongPhase.length) throw new Error(`wave-runner: an issue's phase is its wave's own (${WAVES.map(w => `${w.halt} is ${w.phase}`).join(', ')}), or omitted: ${wrongPhase.join(', ')}`)
}

for (const [wi, w] of WAVES.entries()) {
  phase(w.phase)
  // An issue behind a parked one is skipped by name: never dispatched, never dropped.
  const held = w.issues.filter(i => waitingOn(i).length)
  const go = w.issues.filter(i => !held.includes(i))
  for (const i of held) {
    const why = `depends on ${waitingOn(i).join(', ')}, which is parked`
    stopped.add(i.id)
    log(`${i.id}: skipped — ${why}`)
    results.push({ id: i.id, skipped: true, reason: why })
  }
  // NEVER DROP AN ISSUE. parallel() resolves a thunk whose agent() threw to null, and dropping the
  // nulls would let the wave pass over unfinished work. A throw leg() marked is LEG_ABORTED, a stray
  // null is named the same way, and an unmarked throw (the runner's own bug) is re-thrown.
  const out = (await parallel(go.map(i => () => runIssue(i, w.phase).catch(e =>
    (e && e[LEG_THREW])
      ? { id: i.id, outcome: OUTCOME.LEG_ABORTED, error: `${e[LEG_THREW]}: ${e.message}` }
      : { id: i.id, runnerBug: e }))))
    .map((r, k) => r || { id: go[k].id, outcome: OUTCOME.LEG_ABORTED, error: 'the leg resolved to null' })
  const bug = out.find(r => r.runnerBug)
  if (bug) throw bug.runnerBug
  for (const r of out) if (r.outcome === OUTCOME.LEG_ABORTED) log(`${r.id}: LEG_ABORTED — ${r.error}; state unknown, the wave HALTS`)
  for (const r of out) r.leg_notes = legNotes(r.id)
  results.push(...out)
  if (out.some(r => HALTING.includes(r.outcome))) return { halted: w.halt, results }
  // A landing whose post-merge reading was FAIL may have left the trunk red: the run stops at the end of this wave (the pause law).
  const red = out.filter(r => r.post_merge_gate === 'FAIL')
  for (const r of red) log(`${r.id}: LANDED, and its POST_MERGE_GATE read FAIL — ${CFG.trunk} may be red; the wave HALTS (fix it on ${CFG.trunk})`)
  if (red.length) return { halted: w.halt, results }
  for (const r of out) if (!waveOk([r], 1)) { stopped.add(r.id); log(`${r.id}: ${r.outcome} — parked`) }
  // Something parked and no later issue can move: the run ends here (event 3 of the pause law).
  if (!waveOk(out, go.length) && !WAVES.slice(wi + 1).some(x => x.issues.some(i => !waitingOn(i).length))) return { halted: w.halt, results }
}
return { halted: null, results }
