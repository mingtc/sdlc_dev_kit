// KIT-CLASS: KIT — the serial tranche runner. Everything project-specific is in CFG below.
export const meta = {
  name: 'tranche-runner',
  description: 'Run a minted issue tranche serially: per issue one implementer-hat agent (Dev/Refactorer, code or docs path) then a fresh-eyes QA agent; one bounded fix round on FAIL. EVERY close is reviewed, including a park: a parkable issue that comes back blocked goes through a park-QA leg that verifies the park is TRUE (findings evidence-backed, issue in blocked/, no half-landed residue) — PARKED_OK means "parked AND verified", and a park QA that still FAILS the park after one bounded fix round halts the tranche as PARK_UNVERIFIED. Each leg is explicitly provisioned — per-issue model (devModel/qaModel) and effort (devEffort/qaEffort, never undefined for an untyped leg; the frontmatter pin of a leaf worker type governs what the issue leaves unset) at every call site including the fix round and the second QA pass — and may name a .claude/agents/ leaf worker type via devAgentType/qaAgentType.',
  phases: [
    { title: 'Dev', detail: 'one Dev-hat agent per issue, TDD on a work branch (or direct-to-trunk on the docs path); per-issue devModel + devEffort override' },
    { title: 'QA', detail: 'separate fresh-eyes QA-hat agent per issue; lands via the landing script; a park takes the same seam as a park-QA leg (the ratified verdict set, landing always not_applicable) instead of closing unreviewed; per-issue qaModel + qaEffort override' },
  ],
}

// args: { repo, trunk?, remote?, gateCmd?, codePaths?, goldenPaths?, liveRules?, driftRule?,
//         defaultModel?, defaultEffort?,
//         issues: [{id, branch (omitted with docsPath), title (the briefs'), devModel, devEffort, qaModel, qaEffort,
//                   devAgentType?, qaAgentType?, gates?, depends_on?, extraDev?, extraQA?,
//                   role?, docsPath?, parkable?, signoff?, tier?}] }
//
// There is no `slug` field, deliberately: the mover resolves the card path from the id.
//
// `devAgentType` and `qaAgentType` are opt-in, deliberately: a runner that defaulted one would abort a project whose
// agent files were renamed or deleted. Unset, the leg has the brief's HARD CAP and no tools-list leaf guard.
//
// `tier` is 1, 2 or 3, the issue's rigor tier from the run plan: the Dev brief states it, and TIER 1
// skips brainstorming and writing-plans. Unset, the leg runs the full skill chain; any other value is
// refused by name at 0 agents.
//
// `parkable: true` means a Dev status=blocked MAY close the issue, never unreviewed: a park is a
// CLOSE, and every close gets fresh eyes. A park-QA leg verifies the park is TRUE. PASS →
// PARKED_OK; still failing after one bounded fix round → PARK_UNVERIFIED, which halts; no
// verdict → NO_VERDICT, which halts with no fix round.
//
// `signoff` is 'not_needed' or 'recorded' (see THE SIGN-OFF GATE below): the QA brief keeps its
// landing step only for those. Unset, the leg reviews and reports landing=deferred (LAND_READY),
// the branch unmerged. A docs-path issue lands nothing, so it is not asked.

// The parse is guarded so a non-JSON payload is refused naming this runner, at 0 agents. The
// message names the required top-level keys only; the per-issue shape stays in the args comment.
let ARGS
try {
  ARGS = typeof args === 'string' ? JSON.parse(args) : args
} catch (e) {
  throw new Error(`tranche-runner: args must be a JSON object, not prose. Got: ${String(args).slice(0, 60)}\nExpected: { repo, issues: [{id, branch, ...}] } — the full shape is in the "// args:" comment at the top of this file\nUnderlying parse error: ${e.message}`)
}

// ---------------------------------------------------------------------------
// CFG — the only project-specific values in this file. Override any of them per
// run via args; the defaults are the kit's, not any one project's. Keep them in
// sync with the project adapter (AGENTS.md), scripts/verify.sh and KWT_REMOTE.
// ---------------------------------------------------------------------------
const CFG = {
  repo:        ARGS.repo,                                  // REQUIRED: absolute path to the repo
  trunk:       ARGS.trunk       || 'main',                  // the single trunk branch
  // Branches are cut from <remote>/<trunk>, never the local trunk, which may be stale.
  // The runners do not read KWT_REMOTE: pass `remote` to match it on a fork.
  remote:      ARGS.remote      || 'origin',                // the remote whose trunk a branch is cut from
  gateCmd:     ARGS.gateCmd     || './scripts/verify.sh',   // the one-shot gate runner
  // The paths that count as CODE (must go through a work branch). Prose, not globs —
  // it is injected into agent prompts. Mirror scripts/config.sh's CODE_GLOBS.
  codePaths:   ARGS.codePaths   || 'src/**, tests/**, and the build/dependency manifest',
  // Pinned-output paths a behavior-preserving change must not move. '' skips the zero-drift
  // diff (a project with no goldens should pass ''). `??` NOT `||`: with `||`, '' restores the
  // default. The self-test asserts the `??` in both runners.
  goldenPaths: ARGS.goldenPaths ?? 'tests/fixtures tests/golden*',
  // Optional extra ground rule injected verbatim into every prompt: the project's
  // live/destructive-resource rules. See process/doctrine/live-resources.md.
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
if (!CFG.repo) throw new Error('tranche-runner: args.repo is required (absolute path to the repo)')

// THE SIGN-OFF GATE, shared with wave-runner.js and held identical by the self-test. Net-new public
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

// THE TIER LINE, shared with wave-runner.js and held identical by the self-test. The run plan places each issue on
// the rigor-tier ladder (process/doctrine/rigor-tiers.md); the runner carries that into the Dev brief and invents none.
const TIERS = ['1', '2', '3']
// A tier is a number or a string naming one of TIERS: [2] or true is refused, not read through String().
const tierOk = t => (typeof t === 'number' || typeof t === 'string') && TIERS.includes(String(t))
const tierOf = issue => issue.tier === undefined ? 'not set, so run the full skill chain' : `TIER ${issue.tier}`

// An omitted issue list is refused by name, at 0 agents. A misspelled per-issue key is refused by
// name too: `depends_on` defaults to [], so a typo (`depends_ons`) would otherwise run the issue
// solo.
const ISSUE_KEYS = new Set(['id', 'branch', 'title', 'devModel', 'devEffort', 'qaModel', 'qaEffort',
  'devAgentType', 'qaAgentType', 'gates', 'depends_on', 'extraDev', 'extraQA', 'role', 'docsPath',
  'parkable', 'tier', 'signoff'])
// An issue with no id, title or work branch would brief a leg with the word `undefined` (a branch called
// undefined, a board move for an issue of that name), so each is refused by name at 0 agents. A docs-path
// issue has no work branch and is not asked for one. The twin in wave-runner.js reads the same rule.
const needsText = v => typeof v === 'string' && v.trim() !== ''
const issueShape = (it, at) => {
  if (!it || typeof it !== 'object' || Array.isArray(it)) return [`${at} is not an object (got ${JSON.stringify(it)})`]
  const missing = ['id', 'title', ...(it.docsPath ? [] : ['branch'])].filter(k => !needsText(it[k]))
  return missing.length ? [`${needsText(it.id) ? it.id : at} has no ${missing.join(', no ')}`] : []
}
if (Array.isArray(ARGS.issues)) {
  const shapeBad = ARGS.issues.flatMap((it, k) => issueShape(it, `issues[${k}]`))
  if (shapeBad.length) {
    throw new Error(`tranche-runner: every issue needs a non-empty string id and title, and a branch unless it is a docsPath issue: ${shapeBad.join('; ')}. Without them a leg is briefed with "undefined".`)
  }
  const strays = []
  for (const it of ARGS.issues) {
    if (!it || typeof it !== 'object') continue
    for (const k of Object.keys(it)) if (!ISSUE_KEYS.has(k)) strays.push(`${it.id || '<no id>'}.${k}`)
  }
  if (strays.length) {
    throw new Error(`tranche-runner: unrecognised per-issue key(s): ${strays.join(', ')}. ` +
      `Known keys: ${[...ISSUE_KEYS].join(', ')}. A misspelled key would otherwise be silently ` +
      `ignored — which for depends_on means a solo run where you declared a dependency.`)
  }
  const badSignoff = ARGS.issues.filter(it => it && typeof it === 'object' && it.signoff !== undefined && !SIGNOFF.includes(it.signoff))
    .map(it => `${it.id || '<no id>'}.signoff=${JSON.stringify(it.signoff)}`)
  if (badSignoff.length) throw new Error(`tranche-runner: signoff must be ${SIGNOFF.join(' or ')}, or omitted (which holds the landing): ${badSignoff.join(', ')}`)
  const badTier = ARGS.issues.filter(it => it && typeof it === 'object' && it.tier !== undefined && !tierOk(it.tier))
    .map(it => `${it.id || '<no id>'}.tier=${JSON.stringify(it.tier)}`)
  if (badTier.length) throw new Error(`tranche-runner: tier must be ${TIERS.join(', ')}, or omitted: ${badTier.join(', ')}`)
}

if (!Array.isArray(ARGS.issues) || ARGS.issues.length === 0) {
  throw new Error('tranche-runner: args.issues is required and must be a NON-EMPTY array of issue objects. Got: ' + JSON.stringify(ARGS.issues) + '. Expected: { repo, issues: [{id, branch, ...}] }')
}

const DEFAULT_MODEL = CFG.defaultModel
const DEFAULT_EFFORT = CFG.defaultEffort
// An untyped leg's omitted effort MUST resolve to a real value: undefined inherits the session
// default, the biggest burn lever (process/doctrine/model-provisioning.md). The lowest tier and `max`
// are never used here. opts.agentType names a .claude/agents/ leaf worker (`ls .claude/agents/`); its
// frontmatter carries the model/effort/tools contract, so a typed leg sends only the model/effort the
// issue names, as the caller's override — a default sent here would override the pin (§ B.1).
// No agentType ⇒ no key, and behaviour is as if types did not exist.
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

// Own COMMON lines (the rest must match wave-runner.js): 'Repository (' '- Board moves'
const COMMON = `
Repository (work here, absolute path): ${CFG.repo}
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
- Board moves only via ./scripts/move-issue.sh (never move files by hand). The scripts commit+push via the kanban worktree.${CFG.liveRules ? `
- ${CFG.liveRules}` : ''}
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

// PARK_SCHEMA — the park-QA leg's contract. Not QA_SCHEMA: the evidence fields differ. A park
// lands nothing, so `not_applicable` is the true value of `landing`.
const PARK_SCHEMA = {
  type: 'object',
  properties: {
    verdict: { enum: VERDICTS },
    // `verdict` is not required: on a precondition failure (MANUAL step 6) the reviewer sends
    // precondition_failure instead, filed as NO_VERDICT. A separate field keeps VERDICTS at the
    // ratified tokens.
    precondition_failure: { type: 'string', description: 'OPTIONAL. Set ONLY when no verdict can be formed (MANUAL step 6): a gate that could not run, or an AC naming a gate this tree does not hold. Name it. When set, omit verdict and send landing=not_applicable; the run files it as NO_VERDICT, never as a failure. Otherwise OMIT this field — never an empty string, and never a filler such as "N/A" or "none": ANY non-empty value halts the run.' },
    landing: { enum: LANDING, description: 'ALWAYS not_applicable for a park — nothing is merged and the issue stays in blocked/' },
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

// afterPark: this fix round answers a park-QA FAIL, not a QA FAIL of finished work, so the brief says so: the notes name
// what makes the park unverifiable, not an unmet AC. Park-QA has moved the issue back to in_progress, as for any FAIL.
function devPrompt(issue, fixNotes, afterPark) {
  const role = issue.role || 'Dev'
  const roleDoc = role === 'Refactorer' ? '.claude/roles/refactorer.md' : '.claude/roles/dev.md'
  // Optional fields are defaulted, never assumed: `.length` on an absent `depends_on` throws. The
  // FAIL bullets in the briefs name tokens derived from VERDICTS, never a bare `FAIL`, which the
  // schema rejects.
  const deps = Array.isArray(issue.depends_on) ? issue.depends_on : []
  const chain = deps.length
    ? `DEPENDENCY CHAIN — VERIFY FIRST: this issue depends on ${deps.join(', ')} being LANDED on ${CFG.trunk}. Before any work: git log --oneline --grep to confirm each predecessor's "→ qa_complete" landing commit exists on ${CFG.trunk} AND its issue file sits in progress/qa_complete/ or progress/done/. If any link is missing, STOP: return status=blocked with the evidence.`
    : ''
  const workMode = issue.docsPath
    ? `DOCS/PROCESS PATH (direct to trunk, per AGENTS.md: this issue touches NONE of ${CFG.codePaths}): there is NO work branch. Work directly on a fresh-pulled ${CFG.trunk}; commit each logical change straight to ${CFG.trunk} with a [${role}]-prefixed subject and push. If you need a code path, STOP and return blocked: mis-scoped.`
    : `CODE PATH: in your own working copy, git switch --no-track -c ${issue.branch} ${CFG.remote}/${CFG.trunk}; work, commit and push there; last, git switch --detach (it frees the branch for QA).`
  const where = issue.docsPath ? ` (docs path: continue direct on ${CFG.trunk})` : ` on the SAME branch (git switch ${issue.branch}, do not recreate it; last, git switch --detach)`
  const resume = fixNotes
    ? afterPark
      ? `THIS IS A FIX ROUND ON A PARK: park-QA judged your park NOT TRUE as written and moved the issue back to in_progress with these findings — correct exactly what they name${where}, then park it again (status=blocked) with a write-up that holds, or, if the work can now be finished, finish it and hand off as below:\n${fixNotes}`
      : `THIS IS A FIX ROUND: QA bounced the issue back to in_progress with these unmet AC / notes — address exactly these${where}:\n${fixNotes}`
    : `Fresh pickup: move the issue todo → in_progress via ./scripts/move-issue.sh ${issue.id} in_progress --role ${role} --note "picked up". ${workMode}`
  return `Wear the **${role} hat** per ${roleDoc} for issue ${issue.id} (${issue.title}).
${COMMON}
${chain}
${resume}
Requirements:
- Tier: ${tierOf(issue)}. TIER 1 skips brainstorming and writing-plans.
- TDD for code; none for a docs-only diff. A diff touching a path CODE_GLOBS or TEST_GLOBS declares is code: failing test first. Each AC needs an evidence pointer.
- ${CFG.gateCmd} green before handoff; paste the observed result line into test_evidence.
- Every AC has a passing test, or a documented justification in progress.md for why it cannot be automated. For an AC whose deliverable is prose describing code behaviour, being a description is NOT that justification: each behavioural claim needs a test or a file:line QA can check it against.
- ${issue.docsPath ? `Ensure all commits are pushed to ${CFG.trunk}. THEN the board move:` : 'Push the work branch. THEN the board move:'} ./scripts/move-issue.sh ${issue.id} dev_complete --role ${role} --note "..." — the dev_complete move IS part of done-ness; the issue is not done until the board says so.
- Append your session summary to progress.md per your role doc (a [${role}]-prefixed metadata commit to ${CFG.trunk}; code itself stays on the work branch, committed with the [${role}] prefix).
${issue.extraDev || ''}
Return the structured result only.`
}

// The park-QA brief judges THE PARK, not the parking decision: whether the park is TRUE. Whether
// parking was the right call is the PM's question, never this leg's.
//
// Maintainer notes go in `//` comments, never inside a prompt literal: the agent reads the literal
// as instructions, and a backtick in it ends the literal.
// THE PARK WALK AND ITS VERDICTS, shared with wave-runner.js and held identical by the self-test:
// what makes a park true does not depend on which runner asked.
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

function parkPrompt(issue, fixNotes) {
  const round = fixNotes
    ? `THIS IS THE SECOND park-QA pass — the first FAILed and Dev was given one bounded fix round on exactly these findings:\n${fixNotes}\nRe-check them first, then the full walk below.`
    : `This is the first park-QA pass.`
  return `Wear the **QA hat** per .claude/roles/qa.md for issue ${issue.id} (${issue.title}). Dev PARKED this issue: it returned status=blocked and moved the issue to progress/blocked/ with a findings write-up. You are the fresh-eyes reviewer of THE PARK ITSELF.
${COMMON}
${round}
A park is a CLOSE, and every close in this tranche is reviewed. Your question is narrow: **is the park TRUE?**
${parkWalk(issue)}
${issue.extraQA || ''}
Return the structured result only.`
}

// The zero-drift check is an unnumbered continuation of the gates step, deliberately: it is
// conditional, and a conditional item in a hand-numbered list skips a number when absent.
function qaPrompt(issue) {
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
${COMMON}
Procedure (the Dev → QA boundary, code-work flavor):
1. Read the issue file in progress/dev_complete/ (its AC is the contract) and the linked PRD story.
2. ${issue.docsPath ? `DOCS PATH: there is NO branch — the work is already committed direct on ${CFG.trunk}. git pull and review the role-prefixed commits cited in the issue Activity/handoff.` : `git fetch, then git switch ${issue.branch} (from the issue's branch frontmatter).`}
3. Run ${CFG.gateCmd} — anything red that is not pre-existing on ${CFG.trunk} → FAIL outright. This step is UNCONDITIONAL: a docs-path issue has no branch, and it still has a gate.
4. Walk the AC line by line; record PASS/FAIL per bullet with concrete evidence (test name, diff, output). An AC whose deliverable is prose describing code behaviour is graded claim by claim: each behavioural claim tied to a falsifier the suite resolves (name the test) or checked by you at a named file:line. A claim you cannot tie to a test or locate at a file:line leaves the bullet unmet — FAIL_AC, naming the claim; "it is a description" does not excuse it (.claude/roles/qa.md step 4). Record the walk in the card's ## QA Verdict table, one row per AC id plus the shadow-check row (qa.md step 4): both the board move to qa_complete and the landing refuse without it.
5. Binding cross-cut gates for this issue: ${gatesOf(issue)}. A green suite alone is NOT a PASS where a binding gate applies.${driftStep}
6. Verdict:
   - The ratified verdicts, from process/MANUAL.md § The Dev → QA handoff step 6 — their one authoring site: PASS · PASS_AC_CORRECTED (implementation right, the AC's own illustration wrong; correct it with the issue — only when you checked the fact yourself against a citable source; the amendment carries the corrected illustration AND its source) · FAIL_AC · FAIL_REGRESSION · HUMAN_NEEDED (you cannot decide whether an AC is met: write the question with ask.sh and cite it as the row's artifact; it parks for a human and this is never filed as a FAIL). Report the verdict and the landing SEPARATELY: they are two different facts.
   - On a pass (all AC pass w/ evidence, gates green, no Blocker/Critical, and at least one OBSERVED claim in observed — a PASS reported with none is filed NO_VERDICT): ${issue.docsPath ? 'close it — ./scripts/move-issue.sh ' + issue.id + ' qa_complete --role QA --note "<verdict summary>", then set landing=not_applicable: a docs path has NOTHING to land, which is true rather than a workaround.' : !landsOnPass(issue) ? holdLanding(issue) : 'land it — ./scripts/finish-pr.sh ' + issue.id + ' (squash-merge into ' + CFG.trunk + ', deletes the branch, advances the board). Set landing=landed only if that script COMPLETED, and copy its POST_MERGE_GATE: word into post_merge_gate. If you verified the change and deliberately did not land it — a blocked-push regime, a held trunk — that is landing=deferred and it is a SUCCESS: report it, and do not downgrade the verdict to make the outcome look consistent.'} Append the progress.md QA line.
   - If ${CFG.gateCmd} reports a gate that COULD NOT RUN — or an AC names a gate this tree does not hold — you have no evidence about the implementation and so no verdict to issue: stop, set precondition_failure to name it, OMIT verdict, and send landing=not_applicable. Neither FAIL token fits — both assert something false about the code.
   - On a fail: ./scripts/move-issue.sh ${issue.id} in_progress --role QA --note "<unmet AC list>" and return the unmet_ac list with whichever FAILING verdict of ${VERDICTS.filter(v => v.startsWith('FAIL')).join(' / ')} fits — an unmet acceptance criterion vs. a previously-green test this broke (at any severity) or uncovered behaviour it broke at Blocker/Critical severity; a Major/Minor break there is filed and does not fail the review. Do NOT fix code yourself.
${issue.extraQA || ''}
Return the structured result only.`
}

const results = []
let halted = null
// THE PAUSE LAW'S SPLIT (.claude/roles/orchestrator.md § The pause law). HUMAN_NEEDED,
// FAILED_AFTER_FIX_ROUND and BLOCKED_DEV park the issue and the tranche goes on to the next one that
// can move; the tranche halts only when none can. NO_VERDICT, LEG_ABORTED and PARK_UNVERIFIED halt at
// once: the state is unknown or unreviewed, which is not a failure to park.
// `stopped` holds every issue that parked or was skipped behind a parked one; an issue whose
// `depends_on` names one of them cannot move, and is skipped by name.
const stopped = new Set()
const behind = (issue) => (Array.isArray(issue.depends_on) ? issue.depends_on : []).filter(id => stopped.has(id))
function nothingCanMoveAfter(issue) {
  const blocked = new Set(stopped)
  let movable = false
  for (const later of ARGS.issues.slice(ARGS.issues.indexOf(issue) + 1)) {
    if ((Array.isArray(later.depends_on) ? later.depends_on : []).some(id => blocked.has(id))) blocked.add(later.id)
    else movable = true
  }
  return !movable
}
// Records the parked outcome and goes on; the tranche halts here only when nothing later can move.
function parkIssue(issue, record, why) {
  stopped.add(issue.id)
  results.push(record)
  if (nothingCanMoveAfter(issue)) {
    halted = issue.id
    log(`${issue.id}: ${record.outcome} — ${why}; no later issue can move, tranche HALTS here`)
  } else {
    log(`${issue.id}: ${record.outcome} — ${why}; parked, tranche continues`)
  }
}
// Two ways a leg can end with nothing to act on, named — never re-labelled as a verdict or a status
// the leg did not report. Each records the outcome and halts the tranche at this issue.
function devReturnedNothing(issue, label, dev) {
  halted = issue.id
  const error = `${label}:${issue.id}: the Dev leg returned nothing`
  log(`${issue.id}: LEG_ABORTED — ${error}; state unknown, tranche HALTS here`)
  results.push({ id: issue.id, outcome: OUTCOME.LEG_ABORTED, error, dev })
}
function parkReturnedNoVerdict(issue, dev, park) {
  halted = issue.id
  log(`${issue.id}: NO_VERDICT — park review: ${noVerdictWhy(park)}; the park is unreviewed; tranche HALTS here`)
  results.push({ id: issue.id, outcome: OUTCOME.NO_VERDICT, dev, park })
}

for (const issue of ARGS.issues) {
  if (halted) { results.push({ id: issue.id, skipped: true, reason: `tranche halted at ${halted}` }); continue }
  const waiting = behind(issue)
  if (waiting.length) {
    stopped.add(issue.id)
    log(`${issue.id}: skipped — depends on ${waiting.join(', ')}, parked`)
    results.push({ id: issue.id, skipped: true, reason: `depends on ${waiting.join(', ')}, which is parked` })
    continue
  }
  // A throwing leg must not take the run with it: the issue in flight is LEG_ABORTED, the tranche
  // halts, and earlier outcomes are kept. Only a throw leg() marked is caught; the runner's own bug
  // is re-thrown. process/MANUAL.md § The RUN-OUTCOME vocabulary.
  try {

    // No per-issue phase(): provision()'s `phase` argument assigns each agent to a group that
    // meta.phases declares, and a global phase() here would add undeclared ones.
    log(`${issue.id}: Dev round starting`)
    let dev = await leg(devPrompt(issue, null), provision(`dev:${issue.id}`, 'Dev', issue.devModel, issue.devEffort, issue.devAgentType, DEV_SCHEMA, !issue.docsPath))
    if (!devAnswered(dev)) { devReturnedNothing(issue, 'dev', dev); continue }
    if (dev.status !== 'dev_complete') {
      if (!(issue.parkable && dev.status === 'blocked')) {
        parkIssue(issue, { id: issue.id, outcome: OUTCOME.BLOCKED_DEV, dev }, 'Dev could not proceed and the issue is not parkable')
        continue
      }
      // A park closes the issue ONLY once park-QA has verified it: PARKED_OK is unreachable
      // without a park-QA PASS.
      log(`${issue.id}: Dev PARKED the issue — park-QA round starting (no close without review)`)
      // Park-QA uses the issue's own qaModel/qaEffort/qaAgentType: a park review must not
      // silently escalate or degrade.
      let park = await leg(parkPrompt(issue, null), provision(`park-qa:${issue.id}`, 'QA', issue.qaModel, issue.qaEffort, issue.qaAgentType, PARK_SCHEMA))
      // Only a ratified FAIL spends the park fix round; no verdict is NO_VERDICT, and halts.
      if (!formedVerdict(park)) { parkReturnedNoVerdict(issue, dev, park); continue }
      if (park.verdict === 'HUMAN_NEEDED') {
        parkIssue(issue, { id: issue.id, outcome: OUTCOME.HUMAN_NEEDED, dev, park }, 'park-QA: the park awaits a human')
        continue
      }
      if (!isPass(park.verdict)) {
        log(`${issue.id}: park-QA ${park.verdict} — one bounded fix round`)
        const parkNotes = `${(((park && park.unmet) || []).join('\n'))}\n${(park && park.notes) || ''}`
        dev = await leg(devPrompt(issue, parkNotes, true), provision(`dev-park-fix:${issue.id}`, 'Dev', issue.devModel, issue.devEffort, issue.devAgentType, DEV_SCHEMA, !issue.docsPath))
        if (!devAnswered(dev)) { devReturnedNothing(issue, 'dev-park-fix', dev); continue }
        if (dev.status === 'dev_complete') {
          // The fix round withdrew the park and finished the work — it is no longer a park,
          // so it takes the ordinary QA leg below rather than a second park-QA.
          log(`${issue.id}: park withdrawn by the fix round — falling through to the ordinary QA leg`)
        } else {
          park = await leg(parkPrompt(issue, parkNotes), provision(`park-qa2:${issue.id}`, 'QA', issue.qaModel, issue.qaEffort, issue.qaAgentType, PARK_SCHEMA))
          if (!formedVerdict(park)) { parkReturnedNoVerdict(issue, dev, park); continue }
        }
      }
      if (dev.status !== 'dev_complete') {
        // The verdict alone decides a park's close; no halt keys on the landing field.
        if (park && isPass(park.verdict)) {
          results.push({ id: issue.id, outcome: OUTCOME.PARKED_OK, dev, park })
          log(`${issue.id}: PARKED and VERIFIED by park-QA (tranche continues)`)
        } else {
          halted = issue.id
          results.push({ id: issue.id, outcome: OUTCOME.PARK_UNVERIFIED, dev, park })
          log(`${issue.id}: PARK_UNVERIFIED — the park could not be verified; tranche HALTS here`)
        }
        continue
      }
    }

    log(`${issue.id}: QA round starting`)
    let qa = await leg(qaPrompt(issue), provision(`qa:${issue.id}`, 'QA', issue.qaModel, issue.qaEffort, issue.qaAgentType, QA_SCHEMA))

    // Only a ratified FAIL spends the fix round (formedVerdict reads VERDICTS, so a new token still
    // reaches here); no verdict is NO_VERDICT, below.
    // A HUMAN_NEEDED row is a question, not a FAIL: the issue parks and Dev is not sent to fix an AC that needs an answer.
    if (formedVerdict(qa) && qa.verdict === 'HUMAN_NEEDED') {
      parkIssue(issue, { id: issue.id, outcome: OUTCOME.HUMAN_NEEDED, dev, qa }, 'the issue awaits a human; no fix round')
      continue
    }
    if (formedVerdict(qa) && !isPass(qa.verdict)) {
      log(`${issue.id}: QA ${qa.verdict} — one bounded fix round`)
      const notes = `${(qa.unmet_ac || []).join('\n')}\n${qa.notes || ''}`
      // Same provisioning as the fresh pickup: a bounce must not silently escalate the model or
      // the effort. There is no third round: a second FAIL calls for a different approach or
      // author (process/doctrine/fix-execution.md § A.5c).
      dev = await leg(devPrompt(issue, notes), provision(`dev-fix:${issue.id}`, 'Dev', issue.devModel, issue.devEffort, issue.devAgentType, DEV_SCHEMA, !issue.docsPath))
      if (!devAnswered(dev)) { devReturnedNothing(issue, 'dev-fix', dev); continue }
      if (dev.status === 'dev_complete') {
        qa = await leg(qaPrompt(issue), provision(`qa2:${issue.id}`, 'QA', issue.qaModel, issue.qaEffort, issue.qaAgentType, QA_SCHEMA))
      }
    }

    // The halt keys on the VERDICT, never on the landing: a deferred landing is a success. No
    // verdict is not a FAIL: it is NO_VERDICT (process/MANUAL.md § The RUN-OUTCOME vocabulary), and
    // it halts because the issue is unreviewed.
    if (!formedVerdict(qa)) {
      halted = issue.id
      log(`${issue.id}: NO_VERDICT — ${noVerdictWhy(qa)}; the issue is unreviewed; tranche HALTS here`)
      results.push({ id: issue.id, outcome: OUTCOME.NO_VERDICT, dev, qa })
      continue
    }
    if (qa.verdict === 'HUMAN_NEEDED') {
      parkIssue(issue, { id: issue.id, outcome: OUTCOME.HUMAN_NEEDED, dev, qa }, 'the second review asks a human')
      continue
    }
    if (!isPass(qa.verdict)) {
      // FAILED, not PARKED: the issue is left in in_progress/.
      parkIssue(issue, { id: issue.id, outcome: OUTCOME.FAILED_AFTER_FIX_ROUND, dev, qa }, 'the fix round did not cure it')
      continue
    }
    // A PASS that did not land is LAND_READY: still a success, and named as such.
    if (qa.landing === 'landed' || qa.landing === 'not_applicable') {
      log(`${issue.id}: LANDED`)
      results.push({ id: issue.id, outcome: OUTCOME.LANDED, qa_evidence: qa.ac_walk, gates: qa.gate_evidence, post_merge_gate: qa.post_merge_gate })
      // A landing whose post-merge reading was FAIL may have left the trunk red: the tranche stops here (the pause law).
      if (qa.post_merge_gate === 'FAIL') {
        halted = issue.id
        log(`${issue.id}: LANDED, and its POST_MERGE_GATE read FAIL — ${CFG.trunk} may be red; tranche HALTS here (fix it on ${CFG.trunk})`)
      }
    } else {
      log(`${issue.id}: LAND_READY (verified; landing deferred)${heldNext(issue)} — tranche continues`)
      results.push({ id: issue.id, outcome: OUTCOME.LAND_READY, qa_evidence: qa.ac_walk, gates: qa.gate_evidence })
    }
  } catch (e) {
    if (!(e && e[LEG_THREW])) throw e   // the runner's own bug: stays loud, never an outcome
    halted = issue.id
    const error = `${e[LEG_THREW]}: ${e.message}`
    log(`${issue.id}: LEG_ABORTED — ${error}; state unknown, tranche HALTS here`)
    results.push({ id: issue.id, outcome: OUTCOME.LEG_ABORTED, error })
  }
}

for (const r of results) if (r.outcome) r.leg_notes = legNotes(r.id)
return { halted, results }
