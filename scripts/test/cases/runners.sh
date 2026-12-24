# KIT-CLASS: MIXED — self-test harness, workflow-runner cases. See process/EXTRACTION.md.
# =============================================================================
# scripts/test/cases/runners.sh — sourced by scripts/test/run.sh, never run on its own.
# The workflow runners and agent definitions: schemas, verdicts, briefs, leg outcomes,
# model pins, riders, provisioning, and the settings example.
# =============================================================================

# =============================================================================
# A SCHEMA'S `required` MUST NAME PROPERTIES THE SCHEMA DEFINES
# =============================================================================
# A `required` naming an undefined property means the schema cannot validate. `node --check`
# cannot see it (the defect is semantic), and the VERDICTS enum case is a different
# assertion. The extractor keys on `^const <NAME>_SCHEMA`, so every schema is covered. One
# direction only: "a property no consumer reads" would fire on legitimate keys, while an
# undefined `required` name is always a defect.
_schema_extract_awk() {
  cat <<'AWKEOF'
/^const [A-Za-z_]+_SCHEMA[[:space:]]*=/ { s=$2; inprops=0; next }
s == "" { next }
/^[[:space:]]*properties:[[:space:]]*\{/ { inprops=1; next }
inprops && /^[[:space:]]{2}\},?[[:space:]]*$/ { inprops=0; next }
inprops && /^[[:space:]]{4}[A-Za-z_]+:/ {
  k=$1; sub(/:.*/,"",k); gsub(/[[:space:]]/,"",k); print s "|prop|" k; next
}
/^[[:space:]]*required:[[:space:]]*\[/ {
  line=$0; sub(/^[^[]*\[/,"",line); sub(/\].*/,"",line)
  n=split(line, a, ",")
  for (i=1;i<=n;i++) { v=a[i]; gsub(/[[:space:]'\''"]/,"",v); if (v!="") print s "|req|" v }
  next
}
/^\}/ { s="" }
AWKEOF
}

# _schema_audit <file> <label> -> prints findings; echoes "<n_schemas> <n_bad>"
_schema_audit() {
  local f="$1" lab="$2" ex n=0 bad=0 sch r
  ex="$(mktemp)"
  awk -f <(_schema_extract_awk) "$f" > "$ex"
  while IFS= read -r sch; do
    [ -z "$sch" ] && continue
    n=$(( n + 1 ))
    while IFS= read -r r; do
      [ -z "$r" ] && continue
      if ! awk -F'|' -v s="$sch" '$1==s && $2=="prop"{print $3}' "$ex" | grep -xF "$r" >/dev/null; then
        echo "    ✗ ${lab} ${sch}: required names '${r}' which properties does not define"
        bad=$(( bad + 1 ))
      fi
    done < <(awk -F'|' -v s="$sch" '$1==s && $2=="req"{print $3}' "$ex")
  done < <(cut -d'|' -f1 "$ex" | sort -u)
  rm -f "$ex"
  echo "$n $bad"
}

case_runner_schema_required_defines() {
  cf_reset
  make_sandbox   # for SB_TMP + teardown; this case reads the REAL shipped runners

  local total_schemas=0 total_bad=0 f lab res n bad
  # THE ENUMERATION IS _shipped_runners, NOT A SECOND COPY OF ITS GLOB.
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    lab="$(basename "$f")"
    res="$(_schema_audit "$f" "$lab" | tail -1)"
    _schema_audit "$f" "$lab" | grep '✗' || true
    n="${res%% *}"; bad="${res##* }"
    total_schemas=$(( total_schemas + n )); total_bad=$(( total_bad + bad ))
  done <<EOF
$(_shipped_runners)
EOF

  # ASSERT THE EXTRACTOR, NOT ONLY THE COMPARISON: zero schemas compares zero against zero
  # and passes. Six is the shipped count (DEV/QA/PARK in each of two runners); fewer means
  # the extractor stopped matching.
  [ "$total_schemas" -ge 6 ] \
    || cf "the extractor found only $total_schemas schema(s) — expected at least 6 (DEV/QA/PARK × 2 runners). A count this low means the extractor stopped matching, NOT that the tree is clean."
  [ "$total_bad" -eq 0 ] \
    || cf "$total_bad schema(s) have a required name their properties do not define (listed above)"

  finish "runner schemas: every 'required' name is defined in 'properties' ($total_schemas schemas checked, $total_bad bad)"
  teardown
}

# EVERY SHIPPED RUNNER, disarmed or armed tree — the ONE authoring site for that enumeration.
# Dual spelling: a source tree stores the kit disarmed (`_claude/`) and a built
# kit ships it armed (`.claude/`), so reading whichever exists finds the real shipped tree.
# It does NOT make an in-place run a witness (run.sh's header). case_shipped_runners_parse
# globs the wider `workflows/*.js` on purpose, since a file that cannot parse matters
# whatever its name: do not collapse it into this helper.
_shipped_runners() {
  local f
  for f in "$REAL_REPO_ROOT"/_claude/workflows/*runner*.js "$REAL_REPO_ROOT"/.claude/workflows/*runner*.js; do
    [ -e "$f" ] && printf '%s\n' "$f"
  done
}

# THE TWO RUNNERS CARRY THEIR SCHEMAS BY HAND (no imports; a shared child workflow was declined).
# This case holds their agreement.
_schema_descriptions() {   # <runner file> -> "SCHEMA.field<TAB>description", sorted
  awk -v q="'" '
    /^const [A-Z_]+_SCHEMA = \{/ { s = $2; next }
    s != "" && /^\}/            { s = ""; next }
    s != "" && match($0, /^[[:space:]]+[A-Za-z_]+:[[:space:]]*\{/) {
      f = $1; sub(/:.*$/, "", f)
      key = "description: " q
      i = index($0, key)
      if (i > 0) {
        d = substr($0, i + length(key))
        j = index(d, q)
        if (j > 0) d = substr(d, 1, j - 1)
        print s "." f "\t" d
      } else {
        print s "." f "\t<no description>"
      }
    }
  ' "$1" | sort
}

case_runner_schemas_agree() {
  cf_reset
  make_sandbox   # for SB_TMP + teardown; this case reads the REAL shipped runners

  local a b f found=0 n=0
  a="$SB_TMP/schema-a.txt"; b="$SB_TMP/schema-b.txt"
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    found=$(( found + 1 ))
    case "$found" in
      1) _schema_descriptions "$f" > "$a" ;;
      2) _schema_descriptions "$f" > "$b" ;;
    esac
  done <<EOF
$(_shipped_runners)
EOF

  # ASSERT THE EXTRACTOR TWICE. Either failure makes the diff below compare nothing and pass.
  [ "$found" -eq 2 ] \
    || cf "expected exactly 2 shipped runners, found $found -- a comparison needs two operands, and with fewer this case asserts nothing"
  [ -f "$a" ] && n="$(wc -l < "$a" | tr -d ' ')"
  [ "$n" -ge 10 ] \
    || cf "the extractor found only $n schema field(s) -- expected at least 10. A low count means the extractor stopped matching, NOT that the schemas agree"

  if [ "$found" -eq 2 ] && ! diff -q "$a" "$b" >/dev/null 2>&1; then
    cf "the shipped runners schemas have DIVERGED -- they are hand-maintained copies and nothing else holds them together. Reconcile them, or if a field genuinely belongs to one runner only, say so in that runner's meta.description (which promises the same fields) and widen this case. Diff: $(diff "$a" "$b" | head -6 | tr '\n' ' ')"
  fi

  finish "the two shipped runners' schemas agree field-for-field ($n field(s) compared, descriptions included)"
  teardown
}

# THE RUN-OUTCOME VOCABULARY IS HAND-COPIED INTO BOTH RUNNERS (no imports). This case holds
# both directions: the copies agree with each other, and they project the ratified table in
# process/MANUAL.md, because a pair that drifts together passes an agreement-only check. It
# also asserts that every declared token is returned somewhere in its runner.
_outcome_tokens() {   # <runner file> -> one token per line, sorted
  awk '
    /^const OUTCOME = Object\.freeze\(\{/ { inb=1; next }
    inb && /^\}\)/                         { inb=0; next }
    inb && match($0, /^[[:space:]]+[A-Z_]+:/) { t=$1; sub(/:$/, "", t); print t }
  ' "$1" | sort
}

case_runner_outcome_vocabulary_agrees() {
  cf_reset
  make_sandbox   # for SB_TMP + teardown; this case reads the REAL shipped runners

  local a b f found=0 n=0 t unused=0
  a="$SB_TMP/outcome-a.txt"; b="$SB_TMP/outcome-b.txt"
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    found=$(( found + 1 ))
    case "$found" in
      1) _outcome_tokens "$f" > "$a" ;;
      2) _outcome_tokens "$f" > "$b" ;;
    esac
    # EVERY DECLARED TOKEN IS RETURNED SOMEWHERE IN ITS OWN RUNNER.
    while IFS= read -r t; do
      [ -n "$t" ] || continue
      grep -qF "OUTCOME.$t" "$f" || { unused=$(( unused + 1 )); cf "$(basename "$f"): declares OUTCOME.$t and never returns it -- a vocabulary member the runner cannot produce is documentation, and it still compares equal to its twin"; }
      # ...and spells it one way: a log line reading LAND-READY is a token nobody can grep for.
      case "$t" in *_*) ! grep -qF -- "${t//_/-}" "$f" || cf "$(basename "$f"): spells $t as ${t//_/-}" ;; esac
    done < <(_outcome_tokens "$f")
  done <<EOF
$(_shipped_runners)
EOF

  # ASSERT THE EXTRACTOR TWICE: either failure makes the diff below compare nothing and pass.
  [ "$found" -eq 2 ] \
    || cf "expected exactly 2 shipped runners, found $found -- a comparison needs two operands"
  [ -f "$a" ] && n="$(wc -l < "$a" | tr -d ' ')"
  [ "$n" -ge 6 ] \
    || cf "the extractor found only $n outcome token(s) -- expected at least 6. A low count means the extractor stopped matching, NOT that the vocabularies agree"

  if [ "$found" -eq 2 ] && ! diff -q "$a" "$b" >/dev/null 2>&1; then
    cf "the runners' run-outcome vocabularies have DIVERGED: $(diff "$a" "$b" | tr '\n' ' ')"
  fi

  # ── THE AUTHORITY ARM. Agreement alone cannot see a pair that drifted TOGETHER.
  #    process/MANUAL.md ratifies the vocabulary; each runner PROJECTS it.
  local auth="$SB_TMP/outcome-auth.txt" man="$REAL_REPO_ROOT/process/MANUAL.md" na=0
  if [ -f "$man" ]; then
    awk '
      /^### The RUN-OUTCOME vocabulary/ { inb=1; next }
      inb && /^### /                    { inb=0 }
      inb && match($0, /^\| `[A-Z_]+`/) { t=$0; sub(/^\| `/, "", t); sub(/`.*$/, "", t); print t }
    ' "$man" | sort > "$auth"
    na="$(wc -l < "$auth" | tr -d ' ')"
    # The extractor is asserted before the comparison: an extractor that matched nothing
    # makes "the runner projects the table" true of an empty table, forever.
    [ "$na" -ge 6 ] \
      || cf "the MANUAL.md run-outcome table yielded only $na token(s) — the extractor stopped matching, so pinning the runners to it would compare against almost nothing"
    if [ "$na" -ge 6 ] && [ "$found" -eq 2 ] && ! diff -q "$a" "$auth" >/dev/null 2>&1; then
      cf "the runners' vocabulary does not PROJECT the ratified table in process/MANUAL.md — the two copies may agree with each other and with nothing else: $(diff "$a" "$auth" | tr '\n' ' ')"
    fi
  else
    cf "process/MANUAL.md is absent — the ratified table is the authority this case pins to"
  fi

  finish "the two shipped runners' run-outcome vocabularies agree with EACH OTHER and PROJECT the ratified table in process/MANUAL.md ($n token(s) per runner, $na ratified, $unused unused), and no runner spells a token with a hyphen — both arms, because an authority does not make two hand-copies agree and two hand-copies agreeing does not make either right"
  teardown
}

# =============================================================================
# THE RUNNERS' TWIN CODE IS HELD IDENTICAL
# =============================================================================
# A shared module could carry data only (a child workflow returns no functions, and nesting is
# one level), so the runners copy what they share, and this case holds the copies together:
#   • each block below, anchor line through end line, identical once whole-line comments and
#     blank lines are dropped (comments may differ; code may not);
#   • COMMON line for line, except the lines each runner declares its own in the
#     `// Own COMMON lines` comment above it. A declaration must name exactly one line its
#     twin lacks, so a stale or over-broad one reds instead of exempting a shared line;
#   • every CFG key both runners define, default for default. A key one runner alone defines is
#     one only that runner reads (the wave's worktree bootstrap).
# The guarded parse is not held: its message names the runner and its args shape by design.
_TWIN_BLOCKS='provision()|^const DEFAULT_MODEL =|^}
parkWalk()|^function parkWalk[(]|^}
leg() and the leg-notes trail|^const LEG_THREW =|^const legNotes =
DEV_SCHEMA|^const DEV_SCHEMA =|^}
the verdict and outcome vocabulary through devAnswered|^const VERDICTS =|^const devAnswered =
QA_SCHEMA|^const QA_SCHEMA =|^}
PARK_SCHEMA|^const PARK_SCHEMA =|^}
gatesOf()|^function gatesOf[(]|^}
the sign-off gate|^const SIGNOFF =|^}
the tier line|^const TIERS =|^const tierOf =
the leg-report contract helpers|^const CHILDREN =|^const settled ='

# <file> <start ERE> <end ERE>: the start line through the first LATER line matching end.
# Exits 3 when either anchor is missing, so a lost anchor is never an empty match.
_twin_block() {
  awk -v s="$2" -v e="$3" '
    !on && $0 ~ s        { on = 1; first = NR }
    !on                  { next }
    !/^[[:space:]]*(\/\/.*)?$/ { print }
    NR > first && $0 ~ e { closed = 1; exit }
    END                  { if (!closed) exit 3 }
  ' "$1"
}
_common_lines() { awk '/^const COMMON = `$/ { on = 1; next } on && /^`$/ { exit } on' "$1"; }
_own_common()   { sed -n 's#^// Own COMMON lines[^:]*: ##p' "$1" | grep -oE "'[^']+'" | sed "s/^'//; s/'\$//"; }
_cfg_defaults() {   # key: default, comments and alignment dropped
  awk '/^const CFG = \{/ { on = 1; next } on && /^\}/ { exit } on' "$1" \
    | grep -v '^[[:space:]]*//' | sed 's#[[:space:]]*//.*$##; s/[[:space:]][[:space:]]*/ /g; s/^ //'
}

case_runner_twin_code_is_identical() {
  cf_reset
  local f w="" t="" found=0
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    found=$(( found + 1 ))
    case "$(basename "$f")" in wave-runner.js) w="$f" ;; tranche-runner.js) t="$f" ;; esac
  done <<EOF
$(_shipped_runners)
EOF
  if [ "$found" -ne 2 ] || [ -z "$w" ] || [ -z "$t" ]; then
    cf "expected wave-runner.js and tranche-runner.js, found $found runner(s) -- parity needs both operands"
    finish "the runners' twin code is identical"
    return
  fi

  # ── THE BLOCKS ─────────────────────────────────────────────────────────────
  local name s e a b nb=0 nl=0
  while IFS='|' read -r name s e; do
    a="$(_twin_block "$w" "$s" "$e")" || { cf "wave-runner.js: $name's anchors ($s … $e) no longer match -- re-anchor this case"; continue; }
    b="$(_twin_block "$t" "$s" "$e")" || { cf "tranche-runner.js: $name's anchors ($s … $e) no longer match -- re-anchor this case"; continue; }
    nb=$(( nb + 1 )); nl=$(( nl + $(printf '%s\n' "$a" | wc -l) ))
    [ "$a" = "$b" ] \
      || cf "$name differs between the runners (< wave, > tranche): $(diff <(printf '%s\n' "$a") <(printf '%s\n' "$b") | grep '^[<>]' | sed -n '1,4p' | cut -c1-140 | tr '\n' ' ')"
  done <<EOF
$_TWIN_BLOCKS
EOF
  # CONTROL: one character changed in a copy's gatesOf must change the extraction.
  [ "$(_twin_block <(sed 's/the suite alone is the bar/the suite alone is the baR/' "$t") '^function gatesOf[(]' '^}')" \
    != "$(_twin_block "$t" '^function gatesOf[(]' '^}')" ] \
    || cf "(control) a one-character edit to gatesOf did not change the extracted block -- the block comparison cannot bite"

  # ── COMMON ─────────────────────────────────────────────────────────────────
  local cw ct side own twin lab tlab p line n rest rest_w="" rest_t=""
  cw="$(_common_lines "$w")"; ct="$(_common_lines "$t")"
  for side in wave tranche; do
    if [ "$side" = wave ]; then f="$w"; own="$cw"; twin="$ct"; lab=wave-runner.js; tlab=tranche-runner.js
    else f="$t"; own="$ct"; twin="$cw"; lab=tranche-runner.js; tlab=wave-runner.js; fi
    rest="$own"
    while IFS= read -r p; do
      [ -n "$p" ] || continue
      line="$(printf '%s\n' "$own" | P="$p" awk 'index($0, ENVIRON["P"]) == 1')"
      n="$(printf '%s' "$line" | grep -c '^' || true)"
      if [ "$n" -eq 0 ]; then
        cf "$lab declares '$p' an own COMMON line and its COMMON has no such line -- drop the stale declaration"
      elif [ "$n" -gt 1 ]; then
        cf "$lab's own-line declaration '$p' matches $n COMMON lines -- a declaration names one line"
      elif printf '%s\n' "$twin" | grep -xF -- "$line" >/dev/null; then
        cf "$lab declares '$p' its own, and $tlab's COMMON has that line too -- it is shared, so drop the declaration"
      fi
      rest="$(printf '%s\n' "$rest" | P="$p" awk 'index($0, ENVIRON["P"]) != 1')"
    done < <(_own_common "$f")
    if [ "$side" = wave ]; then rest_w="$rest"; else rest_t="$rest"; fi
  done
  local ns; ns="$(printf '%s\n' "$rest_w" | grep -c . || true)"
  [ "$ns" -ge 8 ] \
    || cf "only $ns shared COMMON line(s) extracted -- the extractor stopped matching, or the declarations swallowed the block"
  [ "$rest_w" = "$rest_t" ] \
    || cf "COMMON differs in a line neither runner declares its own (< wave, > tranche) -- make them match, or declare it in the '// Own COMMON lines' comment: $(diff <(printf '%s\n' "$rest_w") <(printf '%s\n' "$rest_t") | grep '^[<>]' | sed -n '1,4p' | cut -c1-140 | tr '\n' ' ')"

  # ── CFG DEFAULTS ───────────────────────────────────────────────────────────
  local dw dt k ks=0 solo=""
  dw="$(_cfg_defaults "$w")"; dt="$(_cfg_defaults "$t")"
  while IFS= read -r k; do
    [ -n "$k" ] || continue
    if printf '%s\n' "$dt" | grep "^$k:" >/dev/null; then
      ks=$(( ks + 1 ))
      [ "$(printf '%s\n' "$dw" | grep "^$k:")" = "$(printf '%s\n' "$dt" | grep "^$k:")" ] \
        || cf "CFG.$k's default differs: wave '$(printf '%s\n' "$dw" | grep "^$k:")' vs tranche '$(printf '%s\n' "$dt" | grep "^$k:")'"
    else solo="$solo wave:$k"; fi
  done < <(printf '%s\n' "$dw" | sed -n 's/^\([A-Za-z_]*\):.*/\1/p')
  for k in $(printf '%s\n' "$dt" | sed -n 's/^\([A-Za-z_]*\):.*/\1/p'); do
    printf '%s\n' "$dw" | grep "^$k:" >/dev/null || solo="$solo tranche:$k"
  done
  [ "$ks" -ge 8 ] \
    || cf "only $ks shared CFG key(s) extracted -- the extractor stopped matching"

  finish "the runners' twin code is identical: $nb block(s) ($nl line(s)), $ns shared COMMON line(s) with each runner's own lines declared, $ks shared CFG default(s) (one runner only:${solo:- none})"
}

# =============================================================================
# THE DOCUMENTED goldenPaths ESCAPE MUST ACTUALLY SKIP
# =============================================================================
# A project with no pinned-output corpus passes goldenPaths '' to skip the zero-drift diff.
# `'' || <default>` IS the default, so the CFG default must use `??`, and the drift step's
# own guard must turn the empty value into a skip. Both halves are asserted: either alone
# stays green while the other breaks. The runners are read statically, so this case runs
# without Node.
#
# COMMENTS ARE STRIPPED BEFORE EVERY LOOKUP. The runners' comments name the guard, so with
# the guard ablated a plain grep would still match the prose. Strip toward over-stripping:
# an over-strip reddens loudly, an under-strip passes silently.
case_runner_goldenpaths_empty_skips() {
  cf_reset
  make_sandbox   # for SB_TMP + teardown; this case reads the REAL shipped runners

  local f lab found=0 bad=0
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    lab="$(basename "$f")"
    found=$(( found + 1 ))

    # THE OPERAND IS THE CODE, NOT THE FILE: every `//` comment is stripped first. See the header.
    local code; code="$(sed 's://.*::' "$f")"

    # HALF 1 — the CFG default falls through only on null/undefined.
    if printf '%s\n' "$code" | grep -E '^[[:space:]]*goldenPaths:[[:space:]]*ARGS\.goldenPaths[[:space:]]*\?\?'; then >/dev/null
      :
    else
      bad=$(( bad + 1 ))
      cf "$lab: goldenPaths does not use '??' — with '||' the documented empty-string escape restores the default instead of skipping the zero-drift step, which is the defect this case exists for"
    fi
    # And the specific regression, named so a reader knows what to look for.
    ! printf '%s\n' "$code" | grep -E '^[[:space:]]*goldenPaths:[[:space:]]*ARGS\.goldenPaths[[:space:]]*\|\|' >/dev/null \
      || { bad=$(( bad + 1 )); cf "$lab: goldenPaths is back to '||' — see the comment at that line before changing it"; }

    # HALF 2 — the drift step is guarded by the value, so an empty string skips it.
    # HALF 2 — the drift step is guarded by the value, so an empty string skips it. Two
    # shapes are accepted: `CFG.goldenPaths &&`, or a ternary chain with a prose fallback for
    # derived pins. Either way an empty goldenPaths must not reach the PATH step.
    printf '%s\n' "$code" | grep -E 'CFG\.goldenPaths &&|\? CFG\.goldenPaths$|: CFG\.goldenPaths$' >/dev/null \
      || { bad=$(( bad + 1 )); cf "$lab: the drift step has no guard on CFG.goldenPaths — '??' alone does not produce a skip, it only delivers the empty string to a step that would then run against nothing"; }

    # HALF 2b — AND AN EMPTY PROSE PIN SKIPS TOO: a project with neither pin declared gets no
    # step at all, not a step interpolating an empty rule.
    if printf '%s\n' "$code" | grep -E '^[[:space:]]*driftRule:'; then >/dev/null
      printf '%s\n' "$code" | grep -E 'CFG\.driftRule &&|\? CFG\.driftRule$|: CFG\.driftRule$' >/dev/null \
        || { bad=$(( bad + 1 )); cf "$lab: driftRule is declared and the drift step does not guard on it — a project with no pin of either kind would get a step naming an empty rule, which reads to the agent as a check with nothing to check"; }
    fi

    # HALF 3 — THE STEP TELLS THE AGENT AN EMPTY MATCH IS NOT A PASS. Where a pin is declared
    # and matches nothing, the diff prints nothing and reads like a clean one; this sentence
    # in the brief is the only defence, so it is asserted.
    printf '%s\n' "$code" | grep -F 'treat the zero-drift step as NOT RUN' >/dev/null \
      || { bad=$(( bad + 1 )); cf "$lab: the drift step no longer tells the agent that an empty match is NOT RUN rather than clean — that sentence is the whole defence against a diff over nothing being recorded as a clean zero-drift result"; }
  done <<EOF
$(_shipped_runners)
EOF

  # ASSERT THE EXTRACTOR: zero runners found checks nothing and reads green. Two is the
  # shipped count.
  [ "$found" -ge 2 ] \
    || cf "the extractor found only $found runner(s) — expected at least 2 (wave + tranche). A count this low means the glob stopped matching, NOT that the tree is clean."

  finish "runner goldenPaths: '' SKIPS the zero-drift step — '??' default AND the CFG guard, in every shipped runner ($found runner(s) checked, $bad finding(s))"
  teardown
}

# =============================================================================
# EVERY SHIPPED RUNNER MUST PARSE
# =============================================================================
# `bash -n` cannot read a .js file, so this is the parse check the runners get.
#
# The runners are not standalone modules: they run inside an async wrapper, so a top-level
# `return` is legal there and illegal to a standalone parser. A healthy runner fails a plain
# parse with exactly `Illegal return statement`; a broken one fails with something else. The
# assertion is that the ONLY parse error is the dialect one:
#   healthy: SyntaxError: Illegal return statement      <- expected, tolerated
#   broken:  SyntaxError: Unexpected identifier '...'   <- the real thing, refused
# Do not simplify this into a bare `node --check` and a rc test.
#
# Node is not a kit dependency, so this SKIPS where node is absent, naming the binary.
case_shipped_runners_parse() {
  cf_reset
  if ! command -v node >/dev/null 2>&1; then
    skp "shipped runners parse (only the harness-dialect error is tolerated)" "node is not on PATH, and the kit does not require it -- this case cannot run here"
    return
  fi
  make_sandbox   # for SB_TMP + teardown; this case reads the REAL shipped runners

  local f lab found=0 out rc
  for f in "$REAL_REPO_ROOT"/_claude/workflows/*.js "$REAL_REPO_ROOT"/.claude/workflows/*.js; do
    [ -e "$f" ] || continue
    lab="$(basename "$f")"
    found=$(( found + 1 ))
    out="$(node --input-type=module --check < "$f" 2>&1)"; rc=$?
    if [ "$rc" -eq 0 ]; then
      continue   # parses outright; fine, and means the file has no top-level return
    fi
    # The ONE tolerated failure. Anything else is a real lexical or structural break.
    if printf '%s\n' "$out" | grep 'Illegal return statement'; then >/dev/null
      continue
    fi
    cf "$lab does NOT parse, and the failure is not the tolerated harness-dialect one: $(printf '%s' "$out" | grep -m1 'SyntaxError' || printf '%s' "$out" | head -1). A runner that cannot be loaded fails at 0 agents for every adopter who drives it."
  done

  # ASSERT THE EXTRACTOR. Zero runners found checks nothing and reads green.
  [ "$found" -ge 2 ] \
    || cf "the extractor found only $found runner(s) -- expected at least 2 (wave + tranche). A count this low means the glob stopped matching, NOT that the tree is clean."

  finish "shipped runners parse -- only the harness-dialect error is tolerated ($found runner(s) checked)"
  teardown
}

# CASE — a runner's meta.description says what the runner does, not why a maintainer wrote it so.
#
# The description is a string in the script, not a comment, and it is what every session's skill listing carries, so a
# maintainer's reason in it is read by every session that never runs the runner. Operand: the one line each shipped
# runner opens its description on. Two readings: no rationale marker (a phrase that explains the sentence before it
# instead of adding to what the runner does), and a length bar (a ratchet: raise it only with a why, in the commit that
# grows a description).
case_runner_meta_descriptions_state_what_the_runner_does_not_why() {
  cf_reset
  local f lab line n=0 bar=1000 marker
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    lab="$(basename "$f")"
    line="$(grep -m1 "^  description: '" "$f" || true)"
    [ -n "$line" ] || { cf "$lab: no single-line  description: '...'  inside meta -- re-anchor this case"; continue; }
    n=$(( n + 1 ))
    for marker in 'stated because' 'The price of' 'NOTE that'; do
      printf '%s\n' "$line" | grep -F -- "$marker" >/dev/null && cf "(a) $lab meta.description carries maintainer rationale ('$marker'): it belongs in a comment beside meta, not in every session's skill listing"
    done
    [ "${#line}" -le "$bar" ] || cf "(b) $lab meta.description line is ${#line} characters, over the $bar a skill listing line is held to"
  done <<EOF
$(_shipped_runners)
EOF
  [ "$n" -ge 2 ] || cf "the extractor read only $n runner description(s) -- expected wave and tranche; a count this low means the anchor stopped matching, NOT that the tree is clean"
  finish "no shipped runner's meta.description carries a rationale marker or runs past the listing bar ($n description(s) read)"
}

# One token per line, sorted. Scoped to the ratifying TABLE, not to the section.
_verdict_tokens_manual() {  # <path to MANUAL.md>
  awk '
    /^[[:space:]]*\|[[:space:]]*Verdict[[:space:]]*\|[[:space:]]*Token[[:space:]]*\|/ { intab=1; next }
    intab && /^[[:space:]]*\|[[:space:]]*-+/ { next }
    intab && /^[[:space:]]*\|/ { if (match($0, /`[A-Z_]+`/)) print substr($0, RSTART+1, RLENGTH-2); next }
    intab { intab=0 }
  ' "$1" | sort
}
# One token per line, sorted. Scoped to the DECLARATION, not to the file.
_verdict_tokens_runner() {  # <path to a runner .js>
  sed -n "s/^const VERDICTS = \[\(.*\)\]/\1/p" "$1" | grep -oE "'[A-Z_]+'" | tr -d "'" | sort
}

# =============================================================================
# CASE — THE VERDICT VOCABULARY HAS ONE AUTHORING SITE AND TWO PROJECTIONS.
#
# MANUAL.md § Dev → QA step 6 ratifies the verdict tokens: "Every schema, runner and report
# that carries a verdict copies this list (the self-test holds the runners' copies to it)." A runner whose
# enum misses a member rejects a legitimate verdict at schema validation and halts the run.
#
# Both sides are re-derived from the files, never restated here. The MANUAL extractor reads
# only the rows of the `| Verdict | Token |` table and the runner extractor only the
# `const VERDICTS` declaration, and each is pinned on the side that can fail:
#   • `FAILED_AFTER_FIX_ROUND` is an `outcome:` value in the runners, so a runner extractor
#     that reads past `const VERDICTS` sweeps it in;
#   • a bare `FAIL` is MANUAL prose, so a MANUAL extractor that reads past the table sweeps
#     it in;
#   • the positive `PASS_AC_CORRECTED` pin reddens on a rename rather than going vacuous.
# =============================================================================
case_verdict_enum_projection() {
  cf_reset
  local wf="$REAL_REPO_ROOT/.claude/workflows" manual="$REAL_REPO_ROOT/process/MANUAL.md"
  if [ ! -d "$wf" ]; then
    skp "the verdict vocabulary: one authoring site, two projections" ".claude/workflows/ absent (the kit stores it disarmed; run this from a built kit)"
    return
  fi
  [ -f "$manual" ] || { skp "the verdict vocabulary: one authoring site, two projections" "process/MANUAL.md absent"; return; }

  local ratified n_ratified
  ratified="$(_verdict_tokens_manual "$manual")"
  n_ratified="$(printf '%s\n' "$ratified" | grep -c . || true)"

  # THE INSTRUMENT FIRST. An empty or over-broad extraction would make every
  # comparison below meaningless — empty vs empty "matches", and a scan that swept in
  # neighbouring vocabulary reports a divergence that is not there.
  [ "$n_ratified" -gt 0 ] \
    || cf "no ratified verdict tokens were extracted from MANUAL.md — the '| Verdict | Token |' table moved or was renamed, and every comparison below would be vacuous"
  printf '%s\n' "$ratified" | grep -x 'FAIL' >/dev/null \
    && cf "the MANUAL extractor swept in a bare FAIL — that is prose, not a ratified token: [$ratified]"
  # The one member whose absence has a recorded cost: a runner missing it cannot
  # represent a green review whose landing was correctly deferred.
  printf '%s\n' "$ratified" | grep -x 'PASS_AC_CORRECTED' >/dev/null \
    || cf "the ratified set does not contain PASS_AC_CORRECTED — either the ruling changed or the extractor is wrong: [$ratified]"

  local r name projected n_projected missing extra
  for r in "$wf"/*runner*.js; do
    [ -e "$r" ] || continue
    name="$(basename "$r")"
    projected="$(_verdict_tokens_runner "$r")"
    n_projected="$(printf '%s\n' "$projected" | grep -c . || true)"
    if [ "$n_projected" -eq 0 ]; then
      # A runner with no `const VERDICTS` is not a silent pass. Either it does not
      # carry a verdict (fine, and it should say so) or the declaration moved.
      if grep -q 'verdict' "$r"; then
        cf "$name mentions a verdict but no 'const VERDICTS = [...]' declaration was found — the projection cannot be checked and this is not a pass"
      fi
      continue
    fi
    # THE FAILED_AFTER_FIX_ROUND PIN sits on the runner side: it is an `outcome:` value on a
    # different field, so an extractor that read past `const VERDICTS` would sweep it in.
    printf '%s\n' "$projected" | grep -x 'FAILED_AFTER_FIX_ROUND' >/dev/null \
      && cf "$name's extractor swept in FAILED_AFTER_FIX_ROUND — that is an 'outcome' value on a DIFFERENT field, so the extractor is reading past 'const VERDICTS': [$projected]"
    if [ "$projected" != "$ratified" ]; then
      missing="$(comm -23 <(printf '%s\n' "$ratified") <(printf '%s\n' "$projected") | tr '\n' ' ')"
      extra="$(comm -13 <(printf '%s\n' "$ratified") <(printf '%s\n' "$projected") | tr '\n' ' ')"
      cf "$name's VERDICTS does not project the ratified set — missing: [${missing:-none}] extra: [${extra:-none}]. MANUAL § Dev → QA step 6 is the authoring site; the runner projects it and never re-enumerates it"
    fi
  done

  # --- THIRD LEG: THE PROSE THAT TELLS THE AGENT WHAT TO RETURN ------------------
  # The legs above compare declarations; the prompt is where the agent is told what to send
  # back, and a `verdict=<TOKEN>` outside VERDICTS is rejected at runtime.
  local pr tok bad
  for r in "$wf"/*.js; do
    [ -f "$r" ] || continue
    name="$(basename "$r")"
    projected="$(_verdict_tokens_runner "$r")"
    [ -n "$projected" ] || continue
    # Only the instructing form: bare "PASS/FAIL per bullet" prose is per-AC evidence on a
    # different field.
    pr="$(grep -oE 'verdict[[:space:]]*=[[:space:]]*[A-Z_]+' "$r" | grep -oE '[A-Z_]+$' | sort -u || true)"
    while IFS= read -r tok; do
      [ -n "$tok" ] || continue
      printf '%s\n' "$projected" | grep -x "$tok" >/dev/null \
        || cf "$name's PROMPT instructs 'verdict=$tok', which its own VERDICTS does not contain — the agent is told to return a value the schema rejects"
    done <<EOF
$pr
EOF
  done

  # Its control: the leg above is vacuous if no runner instructs a verdict, so inject one
  # that is NOT ratified and require the check to name it. $SB_TMP is empty here (no
  # make_sandbox), so fall back to a mktemp dir, and remove the parent as well as the child.
  local pctl="$SB_TMP" pctl_own=""
  [ -n "$pctl" ] || { pctl="$(mktemp -d)"; _scratch_register "$pctl"; pctl_own=1; }
  mkdir -p "$pctl/pctl"
  if [ -f "$wf/tranche-runner.js" ]; then
    sed 's/Do NOT fix code yourself\./Do NOT fix code yourself. return verdict=BOGUS/' \
      "$wf/tranche-runner.js" > "$pctl/pctl/tranche-runner.js"
    bad="$(grep -oE 'verdict[[:space:]]*=[[:space:]]*[A-Z_]+' "$pctl/pctl/tranche-runner.js" | grep -oE '[A-Z_]+$' | sort -u || true)"
    printf '%s\n' "$bad" | grep -x 'BOGUS' >/dev/null \
      || cf "(control) the prompt extractor did not see an injected 'verdict=BOGUS' — the third leg cannot bite"
  else
    cf "(control) tranche-runner.js not found — the prompt-prose control could not run"
  fi
  rm -rf "$pctl/pctl"
  [ -n "$pctl_own" ] && rm -rf "$pctl"

  # --- REDDENING CONTROL: drop a member from a COPY and the comparison must fail --
  # Without this the loop above passes whenever both sides are equal, including when
  # the extractors are both broken in the same direction.
  local ctl="$SB_TMP" ctl_own=""
  [ -n "$ctl" ] || { ctl="$(mktemp -d)"; _scratch_register "$ctl"; ctl_own=1; }   # removed at the end, parent and all
  mkdir -p "$ctl/vctl"
  local src="$wf/wave-runner.js"
  if [ -f "$src" ]; then
    sed "s/'PASS_AC_CORRECTED', //" "$src" > "$ctl/vctl/wave-runner.js"
    local ablated
    ablated="$(_verdict_tokens_runner "$ctl/vctl/wave-runner.js")"
    [ "$ablated" != "$ratified" ] \
      || cf "(control) dropping PASS_AC_CORRECTED from a copy of wave-runner.js did NOT change the extracted set — the extractor is not reading the declaration, so the comparison above proves nothing"
    printf '%s\n' "$ablated" | grep -x 'PASS_AC_CORRECTED' >/dev/null \
      && cf "(control) the ablated copy still yields PASS_AC_CORRECTED — the ablation did not take"
    comm -23 <(printf '%s\n' "$ratified") <(printf '%s\n' "$ablated") | grep -x 'PASS_AC_CORRECTED' >/dev/null \
      || cf "(control) the comparison does not name PASS_AC_CORRECTED as the missing member, so a real drift would be reported without saying what drifted"
  else
    cf "(control) wave-runner.js not found at $src — the reddening control could not run"
  fi
  rm -rf "$ctl/vctl"

  # --- REDDENING CONTROL, MANUAL SIDE: the extraction must depend on THAT TABLE ------
  # The `n_ratified > 0` guard only defends deletion. An extractor that reads past the table
  # but stays inside step 6 picks the same tokens out of the prose and stays green, so
  # corrupting the table header must change the extraction. It pins no literal, so a rename
  # cannot make it vacuous.
  mkdir -p "$ctl/mctl"
  sed 's/|[[:space:]]*Verdict[[:space:]]*|[[:space:]]*Token[[:space:]]*|/| Xerdict | Xoken |/' \
    "$manual" > "$ctl/mctl/MANUAL.md"
  if ! grep -q '| Xerdict | Xoken |' "$ctl/mctl/MANUAL.md"; then
    cf "(control) could not corrupt the '| Verdict | Token |' header on a COPY of MANUAL.md — the ablation did not take, so the green above does not establish that the extractor reads that table"
  else
    local m_ablated
    m_ablated="$(_verdict_tokens_manual "$ctl/mctl/MANUAL.md")"
    [ "$m_ablated" != "$ratified" ] \
      || cf "(control) corrupting the ratifying table's header did NOT change the MANUAL extraction — the extractor is not anchored on that table, so it is reading the same tokens out of neighbouring prose and every comparison above is about the wrong operand: [$ratified]"
  fi
  rm -rf "$ctl/mctl"
  [ -n "$ctl_own" ] && rm -rf "$ctl"

  finish "the verdict vocabulary: every *runner*.js VERDICTS array projects MANUAL § Dev → QA step 6's ratified tokens, both sides re-derived from the files, each extractor ablation-proven against its own authority (a dropped member reddens naming itself; a corrupted table header changes the extraction)"
}

# =============================================================================
# CASE — each runner's stray-key guard admits every per-issue field that runner READS.
#
# The operand-set defect (doctrine/instruments.md § A.6): the fields a runner reads are
# derivable from the file, so nothing is maintained by hand.
case_runner_key_guards_admit_every_field_they_read() {
  cf_reset
  local wf="$REAL_REPO_ROOT/.claude/workflows" r name n=0
  [ -d "$wf" ] || _fixture_die "case_runner_key_guards_admit_every_field_they_read: no .claude/workflows/ in the published kit at $REAL_REPO_ROOT"

  for r in "$wf"/*.js; do
    [ -f "$r" ] || continue
    name="$(basename "$r")"
    grep -q 'const ISSUE_KEYS' "$r" || continue
    n=$(( n + 1 ))
    # Declared: the quoted names inside the ISSUE_KEYS literal. Read: every issue.<field> in the
    # file. `issue.sh` is excluded — it is the tail of a path in prose, not a field.
    local missing
    missing="$(python3 - "$r" <<'PY'
import re,sys
s=open(sys.argv[1],encoding='utf-8').read()
m=re.search(r'const ISSUE_KEYS = new Set\(\[(.*?)\]\)', s, re.S)
declared=set(re.findall(r"'([A-Za-z_]+)'", m.group(1))) if m else set()
used={x for x in re.findall(r'issue\.([A-Za-z_]+)', s)} - {'sh'}
print(' '.join(sorted(used - declared)))
PY
)"
    [ -z "$missing" ] \
      || cf "$name reads per-issue field(s) its own ISSUE_KEYS refuses: $missing — every call passing one throws before any agent starts"
  done

  [ "$n" -ge 1 ] \
    || cf "no runner declared an ISSUE_KEYS set — either the guard was removed or its name changed, and this case then asserts nothing"

  # REDDENING CONTROL: drop a name from a COPY and the derivation must report it.
  local ctl="$SB_TMP" ctl_own=""; [ -n "$ctl" ] || { ctl="$(mktemp -d)"; _scratch_register "$ctl"; ctl_own=1; }
  mkdir -p "$ctl/kctl"
  if [ -f "$wf/wave-runner.js" ]; then
    sed "s/'worktreeMode', //" "$wf/wave-runner.js" > "$ctl/kctl/wave-runner.js"
    local ablated
    ablated="$(python3 - "$ctl/kctl/wave-runner.js" <<'PY'
import re,sys
s=open(sys.argv[1],encoding='utf-8').read()
m=re.search(r'const ISSUE_KEYS = new Set\(\[(.*?)\]\)', s, re.S)
declared=set(re.findall(r"'([A-Za-z_]+)'", m.group(1))) if m else set()
used={x for x in re.findall(r'issue\.([A-Za-z_]+)', s)} - {'sh'}
print(' '.join(sorted(used - declared)))
PY
)"
    printf '%s' "$ablated" | grep 'worktreeMode' >/dev/null \
      || cf "(control) dropping worktreeMode from a copy did NOT surface it — the derivation cannot bite"
  else
    cf "(control) wave-runner.js not found — the reddening control could not run"
  fi
  rm -rf "$ctl/kctl"
  [ -n "$ctl_own" ] && rm -rf "$ctl"   # the parent too: removing only the child left it behind

  finish "each runner's ISSUE_KEYS admits every per-issue field that runner actually reads ($n runner(s), derived from the file, ablation-proven)"
}

# THE BRIEF STUB: runs a runner file with `args` from argv (a JSON value) and prints one JSON line,
# { ok, briefs, text } or { ok: false, error, briefs }. `agent()` returns a schema-shaped reply;
# nothing is dispatched. <dest path>
_wf_brief_stub() {
  cat > "$1" <<'STUBEOF'
import fs from 'node:fs'
const [file, argsJson] = process.argv.slice(2)
const src = fs.readFileSync(file, 'utf8').replace(/^export const meta/m, 'const meta')
const briefs = []
const stubFor = (schema) => {
  const o = {}
  for (const [k, v] of Object.entries((schema && schema.properties) || {})) {
    if (v.enum) o[k] = v.enum[0]
    else if (v.type === 'array') o[k] = k === 'observed' ? [{ claim: 'stub', command: 'stub', output: 'stub' }] : []
    else if (v.type === 'integer' || v.type === 'number') o[k] = 0
    else if (v.type === 'boolean') o[k] = true
    else if (v.type === 'object') o[k] = {}
    else o[k] = 'stub'
  }
  return o
}
const agent = async (prompt, opts) => {
  opts = opts || {}
  briefs.push(String(prompt))
  return opts.schema ? stubFor(opts.schema) : 'stub'
}
const parallel = async (t) => Promise.all(t.map((f) => f()))
const pipeline = async (items, ...stages) => Promise.all(items.map(async (it, i) => {
  let acc = it
  for (const s of stages) acc = await s(acc, it, i)
  return acc
}))
const phase = () => {}
const log = () => {}
const args = JSON.parse(argsJson)
const budget = { total: null, spent: () => 0, remaining: () => Infinity }
const body = new Function('agent', 'parallel', 'pipeline', 'phase', 'log', 'args', 'budget',
  'return (async () => { ' + src + ' })()')
try {
  await body(agent, parallel, pipeline, phase, log, args, budget)
  console.log(JSON.stringify({ ok: true, briefs: briefs.length, text: briefs.join(String.fromCharCode(10)) }))
} catch (e) {
  console.log(JSON.stringify({ ok: false, error: String((e && e.message) || e), briefs: briefs.length }))
}
STUBEOF
}

# CASE — the shipped workflow runners COMPOSE every brief they would send, from a realistic
# args payload, without throwing. This is the harness EXERCISING the kit rather than reading
# it: a runner that throws before its first agent cannot be found by reading.
#
# NOTHING IS DISPATCHED. `agent()` is stubbed to return a schema-shaped object, so the script
# runs its real control flow and builds its real prompts at zero agent cost. What is under
# test is the CONTRACT — that a caller following the documented shape can start a run.
case_workflow_briefs_compose_from_a_sparse_payload() {
  cf_reset
  local wf="$REAL_REPO_ROOT/.claude/workflows" stub out n=0
  [ -d "$wf" ] || _fixture_die "case_workflow_briefs_compose_from_a_sparse_payload: no .claude/workflows/ in the published kit at $REAL_REPO_ROOT"
  if ! command -v node >/dev/null 2>&1; then
    skp "the shipped workflow runners compose their briefs from a sparse args payload" "node absent"
    return
  fi

  stub="$(mktemp -d)/stub-run.mjs"; _scratch_register "${stub%/*}"
  _wf_brief_stub "$stub"

  # THE PAYLOAD IS DELIBERATELY SPARSE: only the fields a caller must supply. Every optional
  # per-issue key is omitted.
  local T_ARGS='{"repo":"/tmp/x","issues":[{"id":"ZZ-1","branch":"b","title":"t","devModel":"opus","devEffort":"high","qaModel":"opus","qaEffort":"high"}]}'
  local W_ARGS='{"repo":"/tmp/x","wave1":[{"id":"ZZ-1","branch":"b","title":"t","devModel":"opus","devEffort":"high","qaModel":"opus","qaEffort":"high","worktreeMode":"self","phase":"Wave1","restartNote":"n"}]}'

  _wf_run() { node "$stub" "$1" "$2" 2>&1; }
  _wf_ok()  { printf '%s' "$1" | grep '"ok":true' >/dev/null; }
  _wf_err() { printf '%s' "$1" | sed -n 's/.*"error":"\([^"]*\)".*/\1/p'; }

  # --- tranche-runner, sparse ------------------------------------------------------
  out="$(_wf_run "$wf/tranche-runner.js" "$T_ARGS")"; n=$(( n + 1 ))
  _wf_ok "$out" \
    || cf "tranche-runner THREW composing its briefs from a payload carrying only the required per-issue fields: $(_wf_err "$out")"
  printf '%s' "$out" | grep -F -- "Declare no hat: the seat's .kit/session-role covers this leg; never write that file." >/dev/null \
    || cf "tranche-runner's brief does not tell a leg to declare no hat and never write .kit/session-role"

  # --- wave-runner, sparse + the wave-only fields its own description advertises ----
  out="$(_wf_run "$wf/wave-runner.js" "$W_ARGS")"; n=$(( n + 1 ))
  _wf_ok "$out" \
    || cf "wave-runner THREW composing its briefs from a payload using the wave-only fields meta.description advertises: $(_wf_err "$out")"
  printf '%s' "$out" | grep -F -- "Declare no hat: the seat's .kit/session-role covers this leg; never write that file." >/dev/null \
    || cf "wave-runner's brief does not tell a leg to declare no hat and never write .kit/session-role"

  # --- a MISSPELLED per-issue key must be REFUSED BY NAME, not silently ignored -----
  out="$(_wf_run "$wf/tranche-runner.js" '{"repo":"/tmp/x","issues":[{"id":"ZZ-1","branch":"b","title":"t","devModel":"o","devEffort":"h","qaModel":"o","qaEffort":"h","depends_ons":["ZZ-0"]}]}')"
  _wf_ok "$out" \
    && cf "a misspelled per-issue key (depends_ons) was ACCEPTED — a caller who meant to declare a dependency would get a silent solo run"
  printf '%s' "$out" | grep 'depends_ons' >/dev/null \
    || cf "the misspelled key was refused but not NAMED, so the caller cannot see which key is wrong"

  # --- ABLATION: the exerciser must be able to go red -------------------------------
  # Remove the depends_on guard from a COPY and the throw must come back; otherwise the
  # stub is not running the runner's real control flow.
  local abl; abl="$(dirname "$stub")/abl.js"
  sed 's/Array.isArray(issue.depends_on) ? issue.depends_on : \[\]/issue.depends_on/' \
    "$wf/tranche-runner.js" > "$abl"
  out="$(_wf_run "$abl" "$T_ARGS")"
  _wf_ok "$out" \
    && cf "(ablation) removing the depends_on guard did NOT reproduce the crash — the stub is not running the runner's real control flow, so every green above is empty"

  # ABLATION: the hat bullet removed from a copy must be missed.
  sed '/^- Declare no hat/d' "$wf/tranche-runner.js" > "$abl"
  out="$(_wf_run "$abl" "$T_ARGS")"
  printf '%s' "$out" | grep -F -- "Declare no hat: the seat's .kit/session-role covers this leg; never write that file." >/dev/null \
    && cf "(ablation) the hat bullet removed from a copy of tranche-runner.js was still found — the hat check cannot bite"

  rm -rf "$(dirname "$stub")"
  unset -f _wf_run _wf_ok _wf_err
  finish "both shipped workflow runners compose every brief from a payload carrying only the REQUIRED per-issue fields, refuse a misspelled key by name, and the exerciser is ablation-proven (the depends_on guard removed from a copy) ($n runner(s), nothing dispatched)"
}

# =============================================================================
# CASE — a runner's QA brief tells its leg to land only when the issue records a sign-off decision.
#
# The orchestrator's discriminator parks net-new public surface and never merges it, so a brief that
# said "land it" on every PASS would let a runner leg merge it unattended. The runners fail closed:
# `signoff` of `not_needed` or `recorded` keeps the landing step; anything else, unset
# included, replaces it with a hold that reports landing=deferred. A value outside the two is
# refused by name at 0 agents. A docs-path issue lands nothing and is unchanged.
#
# NOTHING IS DISPATCHED: the briefs come from the stub of the case above and are read as text. This
# shows the runner does not TELL a leg to land; it cannot show that an agent obeys the brief.
# Ablation, per check: the gate forced open in a copy must bring the landing command back for an
# unset issue, and the value check removed must let `approved` through.
# =============================================================================
case_runner_qa_leg_lands_only_on_a_recorded_signoff() {
  cf_reset
  local wf="$REAL_REPO_ROOT/.claude/workflows" stub out r sig n=0 abl dir
  [ -d "$wf" ] || _fixture_die "case_runner_qa_leg_lands_only_on_a_recorded_signoff: no .claude/workflows/ in the published kit at $REAL_REPO_ROOT"
  if ! command -v node >/dev/null 2>&1; then
    skp "a runner's QA brief lands only on a recorded sign-off" "node absent"
    return
  fi
  dir="$(mktemp -d)"; _scratch_register "$dir"; stub="$dir/stub-run.mjs"
  _wf_brief_stub "$stub"

  local BASE='"id":"ZZ-1","branch":"b","title":"t","devModel":"opus","devEffort":"high","qaModel":"opus","qaEffort":"high"'
  local LAND='finish-pr.sh ZZ-1' HELD='sign-off not recorded' CLOSE='move-issue.sh ZZ-1 qa_complete'
  _so_args() {   # <runner file name> <extra per-issue keys: a leading comma, or empty>
    case "$1" in
      tranche-runner.js) printf '{"repo":"/tmp/x","issues":[{%s%s}]}' "$BASE" "$2" ;;
      *)                 printf '{"repo":"/tmp/x","wave1":[{%s,"worktreeMode":"self","phase":"Wave1","restartNote":"n"%s}]}' "$BASE" "$2" ;;
    esac
  }
  _so_has() { printf '%s' "$1" | grep -F -- "$2" >/dev/null; }

  for r in tranche-runner.js wave-runner.js; do
    n=$(( n + 1 ))
    # unset: the brief must not carry the landing command and must carry the hold
    out="$(node "$stub" "$wf/$r" "$(_so_args "$r" '')" 2>&1)"
    _so_has "$out" '"ok":true' || cf "$r threw composing a brief for an issue with no signoff: $(printf '%s' "$out" | cut -c1-200)"
    _so_has "$out" "$LAND" && cf "$r: with no signoff the QA brief still tells the leg to run $LAND — a runner leg can merge net-new public surface on its own PASS"
    _so_has "$out" "$HELD" || cf "$r: with no signoff the QA brief carries no hold ('$HELD'), so the leg is neither told to land nor told not to"
    # the two recorded values keep the landing step and carry no hold
    for sig in not_needed recorded; do
      out="$(node "$stub" "$wf/$r" "$(_so_args "$r" ",\"signoff\":\"$sig\"")" 2>&1)"
      _so_has "$out" '"ok":true' || cf "$r refused signoff=$sig, a documented value: $(printf '%s' "$out" | cut -c1-200)"
      _so_has "$out" "$LAND" || cf "$r: signoff=$sig and the QA brief no longer tells the leg to land ($LAND) — the gate would hold every landing"
      [ "$r" != wave-runner.js ] || _so_has "$out" "$LAND --worktree /tmp/wt-qa-ZZ-1 FROM THE MAIN REPO DIR" || cf "$r: signoff=$sig and a worktree leg's landing names no --worktree, so it would detach the main checkout, the other leg's"
      _so_has "$out" 'copy its POST_MERGE_GATE: word into post_merge_gate' || cf "$r: signoff=$sig and the landing brief does not tell the leg to copy the POST_MERGE_GATE: line into post_merge_gate, the field the halt reads"
      _so_has "$out" "$HELD" && cf "$r: signoff=$sig and the QA brief still carries the hold"
    done
    # a leg in the main checkout has no worktree to name
    out="$(node "$stub" "$wf/$r" "$(_so_args "$r" ',"signoff":"recorded"' | sed 's/,"worktreeMode":"self"//')" 2>&1)"
    _so_has "$out" "$LAND --worktree" && cf "$r: a leg in the main checkout is told to land with --worktree"
    # a value outside the two is refused by name, before any agent starts
    out="$(node "$stub" "$wf/$r" "$(_so_args "$r" ',"signoff":"approved"')" 2>&1)"
    { _so_has "$out" '"ok":false' && _so_has "$out" '"briefs":0' && _so_has "$out" 'signoff'; } \
      || cf "$r did not refuse signoff=approved by name at 0 agents: $(printf '%s' "$out" | cut -c1-200)"
    # a docs-path issue lands nothing: its close is unchanged, and it is not held
    # (the wave payload carries worktreeMode, which the wave runner refuses on a docs issue: it has no branch to review in a worktree)
    out="$(node "$stub" "$wf/$r" "$(_so_args "$r" ',"docsPath":true' | sed 's/,"worktreeMode":"self"//')" 2>&1)"
    _so_has "$out" "$CLOSE" || cf "$r: a docs-path issue's QA brief lost its close ($CLOSE)"
    _so_has "$out" "$HELD" && cf "$r: a docs-path issue lands nothing, yet its QA brief carries the hold"
  done

  # ABLATION: each check must be able to go red.
  abl="$dir/ablated.js"
  for r in tranche-runner.js wave-runner.js; do
    sed 's/SIGNOFF\.includes(issue\.signoff)/true/' "$wf/$r" > "$abl"
    if cmp -s "$abl" "$wf/$r"; then cf "(ablation) the gate expression 'SIGNOFF.includes(issue.signoff)' is not in $r — re-anchor this case"
    else
      out="$(node "$stub" "$abl" "$(_so_args "$r" '')" 2>&1)"
      _so_has "$out" "$LAND" || cf "(ablation) with the gate forced open, $r's brief for an unset issue still held the landing — the case cannot see the gate"
    fi
    sed 's/!SIGNOFF\.includes(it\.signoff)/false/' "$wf/$r" > "$abl"
    if cmp -s "$abl" "$wf/$r"; then cf "(ablation) the value check '!SIGNOFF.includes(it.signoff)' is not in $r — re-anchor this case"
    else
      out="$(node "$stub" "$abl" "$(_so_args "$r" ',"signoff":"approved"')" 2>&1)"
      _so_has "$out" '"ok":true' || cf "(ablation) with the value check removed, $r still refused signoff=approved — the refusal check cannot bite"
    fi
  done


  # THE ROUTE: a LAND_READY from a held issue tells a person how to land it; a deferral for any other
  # reason (signoff recorded) does not. A second stub captures the runner's log lines and answers
  # landing=deferred and no precondition_failure, so the runner reaches its LAND_READY line.
  local stub2="$dir/stub-log.mjs" ROUTE='Next: read the diff'
  sed -e 's/^const log = () => {}$/const logs = []; const log = (m) => logs.push(String(m))/' \
      -e "s/if (v.enum) o\[k\] = v.enum\[0\]/if (v.enum) o[k] = (k === 'landing') ? 'deferred' : v.enum[0]/" \
      -e 's/text: briefs.join(String.fromCharCode(10)) }/text: logs.join(String.fromCharCode(10)) }/' \
      -e 's/^  return o$/  delete o.precondition_failure; return o/' "$stub" > "$stub2"
  if ! grep -q 'logs.push' "$stub2" || ! grep -q "'deferred'" "$stub2" || ! grep -q 'text: logs.join' "$stub2" || ! grep -q 'delete o.precondition_failure' "$stub2"; then
    cf "the log-capturing stub could not be derived from _wf_brief_stub — the stub's lines moved, re-anchor this case"
  else
    for r in tranche-runner.js wave-runner.js; do
      out="$(node "$stub2" "$wf/$r" "$(_so_args "$r" '')" 2>&1)"
      _so_has "$out" 'LAND_READY' || cf "$r: a deferred PASS did not log LAND_READY: $(printf '%s' "$out" | cut -c1-200)"
      _so_has "$out" "$ROUTE" || cf "$r: a held issue's LAND_READY line does not say how a person lands it ('$ROUTE')"
      _so_has "$out" "$LAND" || cf "$r: a held issue's LAND_READY line does not name the landing command ($LAND)"
      out="$(node "$stub2" "$wf/$r" "$(_so_args "$r" ',"signoff":"recorded"')" 2>&1)"
      _so_has "$out" 'LAND_READY' || cf "$r: a deferred PASS with signoff recorded did not log LAND_READY"
      _so_has "$out" "$ROUTE" && cf "$r: a deferral with signoff recorded carries the held route, so it is not a deferral for another reason"
      sed 's/\${heldNext(issue)}//' "$wf/$r" > "$abl"
      if cmp -s "$abl" "$wf/$r"; then cf "(ablation) '\${heldNext(issue)}' is not in $r — re-anchor this case"
      else
        out="$(node "$stub2" "$abl" "$(_so_args "$r" '')" 2>&1)"
        _so_has "$out" "$ROUTE" && cf "(ablation) with the route removed, $r still said how to land — the case cannot see the route"
      fi
    done
  fi

  rm -rf "$dir"
  unset -f _so_args _so_has
  finish "both runners' QA briefs tell a leg to land only when the issue records signoff not_needed or recorded (and to copy the landing's POST_MERGE_GATE: word), hold the landing otherwise (and say how a person lands the held branch), refuse any other value by name at 0 agents, leave a docs-path close alone, and each check is ablation-proven ($n runner(s), nothing dispatched)"
}

# CASE — a prose (non-JSON) `args` is refused at 0 agents, naming the runner and its args shape.
#
# Each runner parses a string `args` inside a guard, so a caller who sends prose learns which
# runner refused and what shape it wanted. Without the guard the raw SyntaxError names neither.
# Control: the same runner accepts a JSON payload sent as a string (the guard's other branch).
# Ablation: the guard removed from a copy must fail the refusal check.
_prose_refused() {   # <stub output> <runner name> <shape token>: 0 when refused as documented
  printf '%s' "$1" | grep -F '"ok":false' >/dev/null \
    && printf '%s' "$1" | grep -F '"briefs":0' >/dev/null \
    && printf '%s' "$1" | grep -F "$2: args must be a JSON object" >/dev/null \
    && printf '%s' "$1" | grep -F "$3" >/dev/null
}

case_runner_refuses_a_prose_payload_by_name() {
  cf_reset
  local wf="$REAL_REPO_ROOT/.claude/workflows" stub out file name shape json n=0
  [ -d "$wf" ] || _fixture_die "case_runner_refuses_a_prose_payload_by_name: no .claude/workflows/ in the published kit at $REAL_REPO_ROOT"
  command -v node >/dev/null 2>&1 || { skp "a prose args payload is refused by name" "node absent"; return; }

  stub="$(mktemp -d)/stub-run.mjs"; _scratch_register "${stub%/*}"
  _wf_brief_stub "$stub"
  local prose='"Please run ZZ-1 then ZZ-2, opus, high effort"'

  while IFS='|' read -r file name shape json; do
    [ -n "$file" ] || continue
    n=$(( n + 1 ))
    out="$(node "$stub" "$wf/$file" "$prose" 2>&1)"
    _prose_refused "$out" "$name" "$shape" \
      || cf "$file did not refuse a prose payload at 0 agents naming '$name' and its shape '$shape': $(printf '%s' "$out" | cut -c1-200)"

    # CONTROL: JSON sent as a string is parsed, not refused.
    out="$(node "$stub" "$wf/$file" "\"$(printf '%s' "$json" | sed 's/"/\\"/g')\"" 2>&1)"
    printf '%s' "$out" | grep -F '"ok":true' >/dev/null \
      || cf "(control) $file refused a valid JSON payload sent as a string: $(printf '%s' "$out" | cut -c1-200)"

    # ABLATION: the guard removed from a copy must fail the check above.
    awk '/^try \{$/ { next } /^\} catch \(e\) \{$/ { skip = 1; next } skip { if (/^\}$/) skip = 0; next } { print }' \
      "$wf/$file" > "$(dirname "$stub")/abl.js"
    if grep -F 'not prose' "$(dirname "$stub")/abl.js" >/dev/null; then
      cf "(ablation) removing the guard from a copy of $file did not take -- the check below would prove nothing"
    else
      out="$(node "$stub" "$(dirname "$stub")/abl.js" "$prose" 2>&1)"
      _prose_refused "$out" "$name" "$shape" \
        && cf "(ablation) $file with its guard removed still passed the refusal check -- the check cannot bite"
    fi
  done <<'EOF'
tranche-runner.js|tranche-runner|issues: [|{"repo":"/tmp/x","issues":[{"id":"ZZ-1","branch":"b","title":"t","devModel":"opus","devEffort":"high","qaModel":"opus","qaEffort":"high"}]}
wave-runner.js|wave-runner|wave1: [|{"repo":"/tmp/x","wave1":[{"id":"ZZ-1","branch":"b","title":"t","devModel":"opus","devEffort":"high","qaModel":"opus","qaEffort":"high"}]}
EOF

  [ "$n" -eq 2 ] || cf "expected 2 runner rows, read $n"
  rm -rf "$(dirname "$stub")"
  finish "a prose args payload is refused at 0 agents naming the runner and its args shape; JSON sent as a string is accepted; the guard removed from a copy fails the check ($n runner(s), nothing dispatched)"
}

# CASE — a QA leg that forms NO verdict is filed as NO_VERDICT, never as FAILED_AFTER_FIX_ROUND.
#
# FAILED_AFTER_FIX_ROUND is composed from a verdict FAIL in the ratified table. A leg that
# returned nothing reviewed nothing (MANUAL step 6's could-not-run rule).
#
# THE STUB DOES NOT FILL OPTIONAL FIELDS (not required, description beginning "OPTIONAL."), or
# every reply would carry precondition_failure: 'stub' and every review would halt as NO_VERDICT.
#
# NOTHING IS DISPATCHED. `agent()` is stubbed and SCRIPTED by label prefix: a prefix mapped to null
# returns null (the leg formed nothing), a prefix mapped to an object returns a schema-shaped reply
# with those fields overridden. Two CONTROL rows hold the neighbours still: a genuine FAIL-then-FAIL
# must stay FAILED_AFTER_FIX_ROUND, and a PASS must stay LANDED — so the case cannot go green by
# relabelling every non-pass.
case_runner_no_verdict_is_not_a_failure() {
  cf_reset
  local wf="$REAL_REPO_ROOT/.claude/workflows" stub out n=0 row name script want got
  [ -d "$wf" ] || _fixture_die "case_runner_no_verdict_is_not_a_failure: no .claude/workflows/ in the published kit at $REAL_REPO_ROOT"
  command -v node >/dev/null 2>&1 || { skp "the review leg that forms no verdict is NO_VERDICT, not a failure" "node absent"; return; }

  stub="$(mktemp -d)/drive.mjs"; _scratch_register "${stub%/*}"
  cat > "$stub" <<'STUBEOF'
import fs from 'node:fs'
const [file, argsJson, scriptJson] = process.argv.slice(2)
const script = JSON.parse(scriptJson)
const src = fs.readFileSync(file, 'utf8').replace(/^export const meta/m, 'const meta')
const stubFor = (schema) => {
  const o = {}
  for (const [k, v] of Object.entries((schema && schema.properties) || {})) {
    if (!((schema.required || []).includes(k)) && /^OPTIONAL\./.test(v.description || '')) continue
    if (v.enum) o[k] = v.enum[0]
    else if (v.type === 'array') o[k] = k === 'observed' ? [{ claim: 'stub', command: 'stub', output: 'stub' }] : []
    else if (v.type === 'integer' || v.type === 'number') o[k] = 0
    else if (v.type === 'boolean') o[k] = true
    else if (v.type === 'object') o[k] = {}
    else o[k] = 'stub'
  }
  return o
}
const agent = async (prompt, opts) => {
  opts = opts || {}
  const pre = String(opts.label || '').split(':')[0]
  if (Object.prototype.hasOwnProperty.call(script, pre)) return script[pre] === null ? null : Object.assign(stubFor(opts.schema), script[pre])
  return opts.schema ? stubFor(opts.schema) : 'stub'
}
const parallel = async (t) => Promise.all(t.map((f) => f()))
const pipeline = async (items, ...stages) => Promise.all(items.map(async (it, i) => { let acc = it; for (const s of stages) acc = await s(acc, it, i); return acc }))
const body = new Function('agent', 'parallel', 'pipeline', 'phase', 'log', 'args', 'budget', 'return (async () => { ' + src + ' })()')
try {
  const r = await body(agent, parallel, pipeline, () => {}, () => {}, JSON.parse(argsJson), { total: null, spent: () => 0, remaining: () => Infinity })
  console.log(((r && r.results) || []).map(x => x.outcome).join(','))
} catch (e) { console.log('THREW:' + String((e && e.message) || e)) }
STUBEOF

  local T_ARGS='{"repo":"/tmp/x","issues":[{"id":"ZZ-1","branch":"b","title":"t","devModel":"opus","devEffort":"high","qaModel":"opus","qaEffort":"high"}]}'
  local W_ARGS='{"repo":"/tmp/x","wave1":[{"id":"ZZ-1","branch":"b","title":"t","devModel":"opus","devEffort":"high","qaModel":"opus","qaEffort":"high","worktreeMode":"self","phase":"Wave1","restartNote":"n"}]}'

  # name | agent script | expected outcome
  while IFS='|' read -r name script want; do
    [ -n "$name" ] || continue
    for row in "tranche-runner.js|$T_ARGS" "wave-runner.js|$W_ARGS"; do
      [ -f "$wf/${row%%|*}" ] || { cf "${row%%|*} not found in $wf"; continue; }
      got="$(node "$stub" "$wf/${row%%|*}" "${row#*|}" "$script" 2>&1)"; n=$(( n + 1 ))
      [ "$got" = "$want" ] \
        || cf "${row%%|*} [$name]: expected $want, got '$got'"
    done
  done <<'ROWS'
first QA leg returned nothing|{"qa":null}|NO_VERDICT
FAIL, fix round, second QA returned nothing|{"qa":{"verdict":"FAIL_AC"},"qa2":null}|NO_VERDICT
verdict outside the ratified set|{"qa":{"verdict":"NOT_A_TOKEN"}}|NO_VERDICT
CONTROL: FAIL, fix round, FAIL again|{"qa":{"verdict":"FAIL_AC"},"qa2":{"verdict":"FAIL_REGRESSION"}}|FAILED_AFTER_FIX_ROUND
CONTROL: PASS, landed|{}|LANDED
ROWS

  rm -rf "$(dirname "$stub")"
  finish "a review leg that forms no verdict is filed as NO_VERDICT in both runners — never FAILED_AFTER_FIX_ROUND — while a real FAIL-twice and a PASS keep their outcomes ($n drive(s), nothing dispatched)"
}

# CASE — a leg that ended with NOTHING is named for that, never as a verdict or a status it did not give.
#
# An absent park verdict is NO_VERDICT (as the issue review's is), and an absent Dev reply
# is LEG_ABORTED (as a thrown leg is): both halt, and neither spends a further leg.
# PARK_UNVERIFIED and BLOCKED_DEV are judgements a reply gives, never the absence of one.
#
# The CONTROL rows hold the neighbours still: a park review that PASSES is PARKED_OK, one that FAILS
# (twice, in the tranche runner) is PARK_UNVERIFIED, and a Dev that REPORTS blocked on an unparkable
# issue is BLOCKED_DEV — so the case cannot go green by relabelling every non-success.
# THE STUB DOES NOT FILL OPTIONAL FIELDS (not required, description beginning "OPTIONAL."), or
# every reply would carry precondition_failure: 'stub' and every review would halt as NO_VERDICT.
case_runner_absent_reply_is_named_not_judged() {
  cf_reset
  local wf="$REAL_REPO_ROOT/.claude/workflows" stub got want f args name park script n=0
  [ -d "$wf" ] || _fixture_die "case_runner_absent_reply_is_named_not_judged: no .claude/workflows/ in the published kit at $REAL_REPO_ROOT"
  command -v node >/dev/null 2>&1 || { skp "a leg that ended with nothing is named, not judged" "node absent"; return; }

  stub="$(mktemp -d)/drive.mjs"; _scratch_register "${stub%/*}"
  cat > "$stub" <<'STUBEOF'
import fs from 'node:fs'
const [file, argsJson, scriptJson] = process.argv.slice(2)
const script = JSON.parse(scriptJson)
const src = fs.readFileSync(file, 'utf8').replace(/^export const meta/m, 'const meta')
const stubFor = (schema) => {
  const o = {}
  for (const [k, v] of Object.entries((schema && schema.properties) || {})) {
    if (!((schema.required || []).includes(k)) && /^OPTIONAL\./.test(v.description || '')) continue
    if (v.enum) o[k] = v.enum[0]
    else if (v.type === 'array') o[k] = k === 'observed' ? [{ claim: 'stub', command: 'stub', output: 'stub' }] : []
    else if (v.type === 'integer' || v.type === 'number') o[k] = 0
    else if (v.type === 'boolean') o[k] = true
    else if (v.type === 'object') o[k] = {}
    else o[k] = 'stub'
  }
  return o
}
const has = (k) => Object.prototype.hasOwnProperty.call(script, k)
const agent = async (prompt, opts) => {
  opts = opts || {}
  const label = String(opts.label || ''), pre = label.split(':')[0]
  const key = has(label) ? label : (has(pre) ? pre : null)
  if (key !== null) {
    if (script[key] === 'THROW') throw new Error('budget ceiling reached')
    return script[key] === null ? null : Object.assign(stubFor(opts.schema), script[key])
  }
  return opts.schema ? stubFor(opts.schema) : 'stub'
}
const parallel = async (t) => Promise.all(t.map(async (f) => { try { return await f() } catch (e) { return null } }))
const pipeline = async (items, ...stages) => Promise.all(items.map(async (it, i) => { let acc = it; for (const s of stages) acc = await s(acc, it, i); return acc }))
const body = new Function('agent', 'parallel', 'pipeline', 'phase', 'log', 'args', 'budget', 'return (async () => { ' + src + ' })()')
try {
  const r = await body(agent, parallel, pipeline, () => {}, () => {}, JSON.parse(argsJson), { total: null, spent: () => 0, remaining: () => Infinity })
  console.log(String(r && r.halted) + '|' + ((r && r.results) || []).map(x => x.id + '=' + (x.outcome || (x.skipped ? 'skipped' : '?'))).join(','))
} catch (e) { console.log('REJECTED:' + String((e && e.message) || e)) }
STUBEOF

  local base='"id":"ZZ-1","branch":"b","title":"t","devModel":"opus","devEffort":"high","qaModel":"opus","qaEffort":"high"'
  local wv=',"worktreeMode":"self","phase":"Wave1","restartNote":"n"'

  # runner | row | parkable | agent script | expected "halted|outcomes"
  while IFS='|' read -r f name park script want_h want_o; do
    [ -n "$f" ] || continue
    [ -f "$wf/$f" ] || { cf "$f not found in $wf"; continue; }
    case "$f" in
      tranche-runner.js) args="{\"repo\":\"/tmp/x\",\"issues\":[{$base,\"parkable\":$park}]}" ;;
      *)                 args="{\"repo\":\"/tmp/x\",\"wave1\":[{$base$wv,\"parkable\":$park}]}" ;;
    esac
    got="$(node "$stub" "$wf/$f" "$args" "$script" 2>&1)"; n=$(( n + 1 ))
    want="$want_h|$want_o"
    [ "$got" = "$want" ] || cf "$f [$name]: expected '$want', got '$got'"
  done <<'ROWS'
tranche-runner.js|park review returned nothing|true|{"dev":{"status":"blocked"},"park-qa":null}|ZZ-1|ZZ-1=NO_VERDICT
wave-runner.js|park review returned nothing|true|{"dev":{"status":"blocked"},"park-qa":null}|wave1|ZZ-1=NO_VERDICT
tranche-runner.js|park verdict outside the set|true|{"dev":{"status":"blocked"},"park-qa":{"verdict":"BOGUS"}}|ZZ-1|ZZ-1=NO_VERDICT
wave-runner.js|park verdict outside the set|true|{"dev":{"status":"blocked"},"park-qa":{"verdict":"BOGUS"}}|wave1|ZZ-1=NO_VERDICT
tranche-runner.js|park FAIL, fix, second park review nothing|true|{"dev":{"status":"blocked"},"park-qa":{"verdict":"FAIL_AC"},"dev-park-fix":{"status":"blocked"},"park-qa2":null}|ZZ-1|ZZ-1=NO_VERDICT
tranche-runner.js|Dev returned nothing|false|{"dev":null}|ZZ-1|ZZ-1=LEG_ABORTED
wave-runner.js|Dev returned nothing|false|{"dev":null}|wave1|ZZ-1=LEG_ABORTED
tranche-runner.js|QA FAIL, fix-round Dev returned nothing|false|{"qa":{"verdict":"FAIL_AC"},"dev-fix":null}|ZZ-1|ZZ-1=LEG_ABORTED
wave-runner.js|QA FAIL, fix-round Dev returned nothing|false|{"qa":{"verdict":"FAIL_AC"},"dev-fix":null}|wave1|ZZ-1=LEG_ABORTED
tranche-runner.js|park FAIL, park-fix Dev returned nothing|true|{"dev":{"status":"blocked"},"park-qa":{"verdict":"FAIL_AC"},"dev-park-fix":null}|ZZ-1|ZZ-1=LEG_ABORTED
tranche-runner.js|CONTROL: park review PASS|true|{"dev":{"status":"blocked"},"park-qa":{"verdict":"PASS"}}|null|ZZ-1=PARKED_OK
wave-runner.js|CONTROL: park review PASS|true|{"dev":{"status":"blocked"},"park-qa":{"verdict":"PASS"}}|null|ZZ-1=PARKED_OK
tranche-runner.js|CONTROL: park review FAIL twice|true|{"dev":{"status":"blocked"},"park-qa":{"verdict":"FAIL_AC"},"dev-park-fix":{"status":"blocked"},"park-qa2":{"verdict":"FAIL_AC"}}|ZZ-1|ZZ-1=PARK_UNVERIFIED
wave-runner.js|CONTROL: park review FAIL|true|{"dev":{"status":"blocked"},"park-qa":{"verdict":"FAIL_AC"}}|wave1|ZZ-1=PARK_UNVERIFIED
tranche-runner.js|CONTROL: Dev reports blocked, unparkable|false|{"dev":{"status":"blocked"}}|ZZ-1|ZZ-1=BLOCKED_DEV
wave-runner.js|CONTROL: Dev reports blocked, unparkable|false|{"dev":{"status":"blocked"}}|wave1|ZZ-1=BLOCKED_DEV
ROWS

  rm -rf "$(dirname "$stub")"
  finish "a park review that formed no verdict is NO_VERDICT (and spends no park fix round), and a Dev leg that returned nothing is LEG_ABORTED, in both runners — while a park PASS, a park FAIL and a REPORTED blocked keep their outcomes ($n drive(s), nothing dispatched)"
}

# CASE — a leg whose agent() THROWS is named LEG_ABORTED and halts the run; no runner drops an issue.
#
# The Workflow runtime's agent() THROWS once the turn's token budget ceiling is reached (and
# on a call it refuses), and parallel() resolves a throwing thunk to null. That null must
# not vanish from the outcomes, and a serial runner must not reject the run and lose the
# outcomes it already recorded.
#
# THE parallel() STUB IS THE RUNTIME'S, NOT THE SIBLING CASE'S: a throwing thunk resolves to
# null, and the call never rejects.
# The all-green row is the CONTROL: nothing throws, nothing halts, every issue is named.
# THE STUB DOES NOT FILL OPTIONAL FIELDS (not required, description beginning "OPTIONAL."), or
# every reply would carry precondition_failure: 'stub' and every review would halt as NO_VERDICT.
case_runner_throwing_leg_is_named_not_dropped() {
  cf_reset
  local wf="$REAL_REPO_ROOT/.claude/workflows" stub got want name script f args n=0
  [ -d "$wf" ] || _fixture_die "case_runner_throwing_leg_is_named_not_dropped: no .claude/workflows/ in the published kit at $REAL_REPO_ROOT"
  command -v node >/dev/null 2>&1 || { skp "a leg whose agent() throws is LEG_ABORTED, not dropped" "node absent"; return; }

  stub="$(mktemp -d)/drive.mjs"; _scratch_register "${stub%/*}"
  cat > "$stub" <<'STUBEOF'
import fs from 'node:fs'
const [file, argsJson, scriptJson] = process.argv.slice(2)
const script = JSON.parse(scriptJson)
const src = fs.readFileSync(file, 'utf8').replace(/^export const meta/m, 'const meta')
const stubFor = (schema) => {
  const o = {}
  for (const [k, v] of Object.entries((schema && schema.properties) || {})) {
    if (!((schema.required || []).includes(k)) && /^OPTIONAL\./.test(v.description || '')) continue
    if (v.enum) o[k] = v.enum[0]
    else if (v.type === 'array') o[k] = k === 'observed' ? [{ claim: 'stub', command: 'stub', output: 'stub' }] : []
    else if (v.type === 'integer' || v.type === 'number') o[k] = 0
    else if (v.type === 'boolean') o[k] = true
    else if (v.type === 'object') o[k] = {}
    else o[k] = 'stub'
  }
  return o
}
const has = (k) => Object.prototype.hasOwnProperty.call(script, k)
const agent = async (prompt, opts) => {
  opts = opts || {}
  const label = String(opts.label || ''), pre = label.split(':')[0]
  const key = has(label) ? label : (has(pre) ? pre : null)
  if (key !== null) {
    if (script[key] === 'THROW') throw new Error('budget ceiling reached')
    return script[key] === null ? null : Object.assign(stubFor(opts.schema), script[key])
  }
  return opts.schema ? stubFor(opts.schema) : 'stub'
}
const parallel = async (t) => Promise.all(t.map(async (f) => { try { return await f() } catch (e) { return null } }))
const pipeline = async (items, ...stages) => Promise.all(items.map(async (it, i) => { let acc = it; for (const s of stages) acc = await s(acc, it, i); return acc }))
const body = new Function('agent', 'parallel', 'pipeline', 'phase', 'log', 'args', 'budget', 'return (async () => { ' + src + ' })()')
try {
  const r = await body(agent, parallel, pipeline, () => {}, () => {}, JSON.parse(argsJson), { total: null, spent: () => 0, remaining: () => Infinity })
  console.log(String(r && r.halted) + '|' + ((r && r.results) || []).map(x => x.id + '=' + (x.outcome || (x.skipped ? 'skipped' : '?'))).join(','))
} catch (e) { console.log('REJECTED:' + String((e && e.message) || e)) }
STUBEOF

  local base='"branch":"b","title":"t","devModel":"opus","devEffort":"high","qaModel":"opus","qaEffort":"high"'
  local wv=',"worktreeMode":"self","restartNote":"n"'
  local T_ARGS="{\"repo\":\"/tmp/x\",\"issues\":[{\"id\":\"ZZ-1\",$base},{\"id\":\"ZZ-2\",$base},{\"id\":\"ZZ-3\",$base}]}"
  local W_ARGS="{\"repo\":\"/tmp/x\",\"wave1\":[{\"id\":\"ZZ-1\",$base$wv,\"phase\":\"Wave1\"},{\"id\":\"ZZ-2\",$base$wv,\"phase\":\"Wave1\"}],\"wave2\":[{\"id\":\"ZZ-3\",$base$wv,\"phase\":\"Wave2\"}]}"

  # runner | row | agent script | expected "halted|outcomes"
  while IFS='|' read -r f name script want_h want_o; do
    [ -n "$f" ] || continue
    [ -f "$wf/$f" ] || { cf "$f not found in $wf"; continue; }
    case "$f" in tranche-runner.js) args="$T_ARGS" ;; *) args="$W_ARGS" ;; esac
    got="$(node "$stub" "$wf/$f" "$args" "$script" 2>&1)"; n=$(( n + 1 ))
    want="$want_h|$want_o"
    [ "$got" = "$want" ] || cf "$f [$name]: expected '$want', got '$got'"
  done <<'ROWS'
tranche-runner.js|ZZ-1 QA throws|{"qa:ZZ-1":"THROW"}|ZZ-1|ZZ-1=LEG_ABORTED,ZZ-2=skipped,ZZ-3=skipped
wave-runner.js|ZZ-1 QA throws|{"qa:ZZ-1":"THROW"}|wave1|ZZ-1=LEG_ABORTED,ZZ-2=LANDED
tranche-runner.js|ZZ-2 QA throws after ZZ-1 landed|{"qa:ZZ-2":"THROW"}|ZZ-2|ZZ-1=LANDED,ZZ-2=LEG_ABORTED,ZZ-3=skipped
wave-runner.js|ZZ-2 QA throws|{"qa:ZZ-2":"THROW"}|wave1|ZZ-1=LANDED,ZZ-2=LEG_ABORTED
tranche-runner.js|every Dev leg throws|{"dev":"THROW"}|ZZ-1|ZZ-1=LEG_ABORTED,ZZ-2=skipped,ZZ-3=skipped
wave-runner.js|every Dev leg throws|{"dev":"THROW"}|wave1|ZZ-1=LEG_ABORTED,ZZ-2=LEG_ABORTED
tranche-runner.js|CONTROL: nothing throws|{}|null|ZZ-1=LANDED,ZZ-2=LANDED,ZZ-3=LANDED
wave-runner.js|CONTROL: nothing throws|{}|null|ZZ-1=LANDED,ZZ-2=LANDED,ZZ-3=LANDED
ROWS

  # A RUNNER BUG STAYS LOUD. Only a throw from agent() is an outcome; a throw from the
  # runner's own code is a defect and must fail the run. So the depends_on guard is removed
  # from a COPY, and each runner must fail the run rather than return one.
  local bugdir="$(dirname "$stub")/bug"; mkdir -p "$bugdir"
  for f in tranche-runner.js wave-runner.js; do
    [ -f "$wf/$f" ] || continue
    sed 's/Array.isArray(issue.depends_on) ? issue.depends_on : \[\]/issue.depends_on/' "$wf/$f" > "$bugdir/$f"
    cmp -s "$wf/$f" "$bugdir/$f" && { cf "$f: the depends_on-guard ablation did not take (the pattern moved), so the loud-bug row proves nothing"; continue; }
    case "$f" in tranche-runner.js) args="$T_ARGS" ;; *) args="$W_ARGS" ;; esac
    got="$(node "$stub" "$bugdir/$f" "$args" '{}' 2>&1)"; n=$(( n + 1 ))
    case "$got" in
      REJECTED:*) ;;
      *) cf "$f: a bug in the runner's own code (depends_on guard removed from a copy) did not fail the run — got '$got'; a runner that files or drops its own bug hides it" ;;
    esac
  done

  rm -rf "$(dirname "$stub")"
  finish "a leg whose agent() throws is named LEG_ABORTED and halts the run in both runners, with no issue dropped and no recorded outcome lost — a bug in the runner's own code still fails the run loudly, and a run where nothing throws is unchanged ($n drive(s), nothing dispatched)"
}

# CASE — the runners park and continue where the pause law says park, and halt where it says halt.
#
# The pause law (.claude/roles/orchestrator.md): an issue that ends HUMAN_NEEDED, FAILED_AFTER_FIX_ROUND
# or BLOCKED_DEV is parked and the run goes on to the next issue that can move, halting only when none
# can; NO_VERDICT, LEG_ABORTED and PARK_UNVERIFIED halt the run, because the issue is unreviewed or its
# state unknown. An issue whose `depends_on` names a parked issue cannot move and is skipped by name.
# A LANDED whose QA leg copied `post_merge_gate: FAIL` from the landing's POST_MERGE_GATE: line halts too (the trunk
# may be red); UNRUNNABLE, its control, does not.
#
# Rows are driven through the shipped runners with a stubbed agent(). The CONTROL rows hold the three
# halting outcomes on their old behaviour, so the case cannot go green by parking everything.
# THE STUB DOES NOT FILL OPTIONAL FIELDS (not required, description beginning "OPTIONAL."), or
# every reply would carry precondition_failure: 'stub' and every review would halt as NO_VERDICT.
case_runners_park_and_continue_where_the_pause_law_says_park() {
  cf_reset
  local wf="$REAL_REPO_ROOT/.claude/workflows" stub got want f name n=0 spec x1 x2 x3 x4 script want_h want_o args i extra w1="" w2=""
  [ -d "$wf" ] || _fixture_die "case_runners_park_and_continue_where_the_pause_law_says_park: no .claude/workflows/ in the published kit at $REAL_REPO_ROOT"
  command -v node >/dev/null 2>&1 || { skp "the runners park and continue where the pause law says park" "node absent"; return; }

  stub="$(mktemp -d)/drive.mjs"; _scratch_register "${stub%/*}"
  cat > "$stub" <<'STUBEOF'
import fs from 'node:fs'
const [file, argsJson, scriptJson] = process.argv.slice(2)
const script = JSON.parse(scriptJson)
const src = fs.readFileSync(file, 'utf8').replace(/^export const meta/m, 'const meta')
const stubFor = (schema) => {
  const o = {}
  for (const [k, v] of Object.entries((schema && schema.properties) || {})) {
    if (!((schema.required || []).includes(k)) && /^OPTIONAL\./.test(v.description || '')) continue
    if (v.enum) o[k] = v.enum[0]
    else if (v.type === 'array') o[k] = k === 'observed' ? [{ claim: 'stub', command: 'stub', output: 'stub' }] : []
    else if (v.type === 'integer' || v.type === 'number') o[k] = 0
    else if (v.type === 'boolean') o[k] = true
    else if (v.type === 'object') o[k] = {}
    else o[k] = 'stub'
  }
  return o
}
const has = (k) => Object.prototype.hasOwnProperty.call(script, k)
const agent = async (prompt, opts) => {
  opts = opts || {}
  const label = String(opts.label || ''), pre = label.split(':')[0]
  const key = has(label) ? label : (has(pre) ? pre : null)
  if (key !== null) {
    if (script[key] === 'THROW') throw new Error('budget ceiling reached')
    return script[key] === null ? null : Object.assign(stubFor(opts.schema), script[key])
  }
  return opts.schema ? stubFor(opts.schema) : 'stub'
}
const parallel = async (t) => Promise.all(t.map(async (f) => { try { return await f() } catch (e) { return null } }))
const pipeline = async (items, ...stages) => Promise.all(items.map(async (it, i) => { let acc = it; for (const s of stages) acc = await s(acc, it, i); return acc }))
const body = new Function('agent', 'parallel', 'pipeline', 'phase', 'log', 'args', 'budget', 'return (async () => { ' + src + ' })()')
try {
  const r = await body(agent, parallel, pipeline, () => {}, () => {}, JSON.parse(argsJson), { total: null, spent: () => 0, remaining: () => Infinity })
  console.log(String(r && r.halted) + '|' + ((r && r.results) || []).map(x => x.id + '=' + (x.outcome || (x.skipped ? 'skipped' : '?'))).join(','))
} catch (e) { console.log('REJECTED:' + String((e && e.message) || e)) }
STUBEOF

  local base='"branch":"b","title":"t","devModel":"opus","devEffort":"high","qaModel":"opus","qaEffort":"high"'
  local wv=',"worktreeMode":"self","restartNote":"n"'
  local FAIL2='"qa:ZZ-1":{"verdict":"FAIL_AC"},"qa2:ZZ-1":{"verdict":"FAIL_AC"}'
  # One row = runner | name | issue count | extra JSON keys for ZZ-1..ZZ-4 ("_" for none) | agent script | halted | outcomes.
  # The tranche runner takes the issues in order; the wave runner takes ZZ-1 and ZZ-2 as wave1 and the rest as wave2.
  while IFS='|' read -r f name spec x1 x2 x3 x4 script want_h want_o; do
    [ -n "$f" ] || continue
    [ -f "$wf/$f" ] || { cf "$f not found in $wf"; continue; }
    args=""; i=0
    for extra in "$x1" "$x2" "$x3" "$x4"; do
      i=$(( i + 1 ))
      [ "$i" -le "$spec" ] || break
      if [ "$extra" = "_" ]; then extra=""; fi
      case "$f" in
        tranche-runner.js) args="$args${args:+,}{\"id\":\"ZZ-$i\",$base$extra}" ;;
        *) if [ "$i" -le 2 ]; then w1="${w1:-}${w1:+,}{\"id\":\"ZZ-$i\",$base$wv,\"phase\":\"Wave1\"$extra}"
           else w2="${w2:-}${w2:+,}{\"id\":\"ZZ-$i\",$base$wv,\"phase\":\"Wave2\"$extra}"; fi ;;
      esac
    done
    case "$f" in
      tranche-runner.js) args="{\"repo\":\"/tmp/x\",\"issues\":[$args]}" ;;
      *) args="{\"repo\":\"/tmp/x\",\"wave1\":[${w1:-}],\"wave2\":[${w2:-}]}"; w1=""; w2="" ;;
    esac
    got="$(node "$stub" "$wf/$f" "$args" "$script" 2>&1)"; n=$(( n + 1 ))
    want="$want_h|$want_o"
    [ "$got" = "$want" ] || cf "$f [$name]: expected '$want', got '$got'"
  done <<ROWS
tranche-runner.js|first issue FAILED twice, the others run|3|_|_|_|_|{$FAIL2}|null|ZZ-1=FAILED_AFTER_FIX_ROUND,ZZ-2=LANDED,ZZ-3=LANDED
wave-runner.js|first issue FAILED twice, wave2 runs|3|_|_|_|_|{$FAIL2}|null|ZZ-1=FAILED_AFTER_FIX_ROUND,ZZ-2=LANDED,ZZ-3=LANDED
tranche-runner.js|first issue HUMAN_NEEDED, the others run|3|_|_|_|_|{"qa:ZZ-1":{"verdict":"HUMAN_NEEDED"}}|null|ZZ-1=HUMAN_NEEDED,ZZ-2=LANDED,ZZ-3=LANDED
wave-runner.js|first issue HUMAN_NEEDED, wave2 runs|3|_|_|_|_|{"qa:ZZ-1":{"verdict":"HUMAN_NEEDED"}}|null|ZZ-1=HUMAN_NEEDED,ZZ-2=LANDED,ZZ-3=LANDED
tranche-runner.js|park-QA HUMAN_NEEDED, the others run|3|,"parkable":true|_|_|_|{"dev:ZZ-1":{"status":"blocked"},"park-qa:ZZ-1":{"verdict":"HUMAN_NEEDED"}}|null|ZZ-1=HUMAN_NEEDED,ZZ-2=LANDED,ZZ-3=LANDED
wave-runner.js|park-QA HUMAN_NEEDED, wave2 runs|3|,"parkable":true|_|_|_|{"dev:ZZ-1":{"status":"blocked"},"park-qa:ZZ-1":{"verdict":"HUMAN_NEEDED"}}|null|ZZ-1=HUMAN_NEEDED,ZZ-2=LANDED,ZZ-3=LANDED
tranche-runner.js|first issue BLOCKED_DEV, the others run|3|_|_|_|_|{"dev:ZZ-1":{"status":"blocked"}}|null|ZZ-1=BLOCKED_DEV,ZZ-2=LANDED,ZZ-3=LANDED
wave-runner.js|first issue BLOCKED_DEV, wave2 runs|3|_|_|_|_|{"dev:ZZ-1":{"status":"blocked"}}|null|ZZ-1=BLOCKED_DEV,ZZ-2=LANDED,ZZ-3=LANDED
tranche-runner.js|the LAST issue FAILED twice halts|3|_|_|_|_|{"qa:ZZ-3":{"verdict":"FAIL_AC"},"qa2:ZZ-3":{"verdict":"FAIL_AC"}}|ZZ-3|ZZ-1=LANDED,ZZ-2=LANDED,ZZ-3=FAILED_AFTER_FIX_ROUND
wave-runner.js|the LAST wave FAILED twice halts|3|_|_|_|_|{"qa:ZZ-3":{"verdict":"FAIL_AC"},"qa2:ZZ-3":{"verdict":"FAIL_AC"}}|wave2|ZZ-1=LANDED,ZZ-2=LANDED,ZZ-3=FAILED_AFTER_FIX_ROUND
tranche-runner.js|the LAST issue HUMAN_NEEDED halts|3|_|_|_|_|{"qa:ZZ-3":{"verdict":"HUMAN_NEEDED"}}|ZZ-3|ZZ-1=LANDED,ZZ-2=LANDED,ZZ-3=HUMAN_NEEDED
wave-runner.js|the LAST wave HUMAN_NEEDED halts|3|_|_|_|_|{"qa:ZZ-3":{"verdict":"HUMAN_NEEDED"}}|wave2|ZZ-1=LANDED,ZZ-2=LANDED,ZZ-3=HUMAN_NEEDED
tranche-runner.js|a dependent of the parked issue is skipped, an independent one runs|3|_|,"depends_on":["ZZ-1"]|_|_|{$FAIL2}|null|ZZ-1=FAILED_AFTER_FIX_ROUND,ZZ-2=skipped,ZZ-3=LANDED
wave-runner.js|a dependent of the parked issue is skipped, an independent one runs|4|_|_|,"depends_on":["ZZ-1"]|_|{$FAIL2}|null|ZZ-1=FAILED_AFTER_FIX_ROUND,ZZ-2=LANDED,ZZ-3=skipped,ZZ-4=LANDED
tranche-runner.js|a chain behind the parked issue leaves nothing to move, so it halts|3|_|,"depends_on":["ZZ-1"]|,"depends_on":["ZZ-2"]|_|{$FAIL2}|ZZ-1|ZZ-1=FAILED_AFTER_FIX_ROUND,ZZ-2=skipped,ZZ-3=skipped
wave-runner.js|every later issue depends on the parked one, so it halts|3|_|_|,"depends_on":["ZZ-1"]|_|{$FAIL2}|wave1|ZZ-1=FAILED_AFTER_FIX_ROUND,ZZ-2=LANDED
tranche-runner.js|CONTROL: NO_VERDICT halts at once|3|_|_|_|_|{"qa:ZZ-1":{"precondition_failure":"gate X could not run"}}|ZZ-1|ZZ-1=NO_VERDICT,ZZ-2=skipped,ZZ-3=skipped
wave-runner.js|CONTROL: NO_VERDICT halts at once|3|_|_|_|_|{"qa:ZZ-1":{"precondition_failure":"gate X could not run"}}|wave1|ZZ-1=NO_VERDICT,ZZ-2=LANDED
tranche-runner.js|CONTROL: LEG_ABORTED halts at once|3|_|_|_|_|{"qa:ZZ-1":"THROW"}|ZZ-1|ZZ-1=LEG_ABORTED,ZZ-2=skipped,ZZ-3=skipped
wave-runner.js|CONTROL: LEG_ABORTED halts at once|3|_|_|_|_|{"qa:ZZ-1":"THROW"}|wave1|ZZ-1=LEG_ABORTED,ZZ-2=LANDED
tranche-runner.js|CONTROL: PARK_UNVERIFIED halts at once|3|,"parkable":true|_|_|_|{"dev:ZZ-1":{"status":"blocked"},"park-qa:ZZ-1":{"verdict":"FAIL_AC"},"dev-park-fix:ZZ-1":{"status":"blocked"},"park-qa2:ZZ-1":{"verdict":"FAIL_AC"}}|ZZ-1|ZZ-1=PARK_UNVERIFIED,ZZ-2=skipped,ZZ-3=skipped
wave-runner.js|CONTROL: PARK_UNVERIFIED halts at once|3|,"parkable":true|_|_|_|{"dev:ZZ-1":{"status":"blocked"},"park-qa:ZZ-1":{"verdict":"FAIL_AC"}}|wave1|ZZ-1=PARK_UNVERIFIED,ZZ-2=LANDED
wave-runner.js|a park beside a halting outcome in one wave still halts|3|_|_|_|_|{"qa:ZZ-1":{"verdict":"HUMAN_NEEDED"},"qa:ZZ-2":{"precondition_failure":"gate X could not run"}}|wave1|ZZ-1=HUMAN_NEEDED,ZZ-2=NO_VERDICT
tranche-runner.js|a landing whose POST_MERGE_GATE read FAIL halts|3|_|_|_|_|{"qa:ZZ-1":{"post_merge_gate":"FAIL"}}|ZZ-1|ZZ-1=LANDED,ZZ-2=skipped,ZZ-3=skipped
wave-runner.js|a landing whose POST_MERGE_GATE read FAIL halts at its wave's end|3|_|_|_|_|{"qa:ZZ-1":{"post_merge_gate":"FAIL"}}|wave1|ZZ-1=LANDED,ZZ-2=LANDED
tranche-runner.js|CONTROL: a POST_MERGE_GATE of UNRUNNABLE does not halt|3|_|_|_|_|{"qa:ZZ-1":{"post_merge_gate":"UNRUNNABLE"}}|null|ZZ-1=LANDED,ZZ-2=LANDED,ZZ-3=LANDED
wave-runner.js|CONTROL: a POST_MERGE_GATE of UNRUNNABLE does not halt|3|_|_|_|_|{"qa:ZZ-1":{"post_merge_gate":"UNRUNNABLE"}}|null|ZZ-1=LANDED,ZZ-2=LANDED,ZZ-3=LANDED
ROWS

  rm -rf "$(dirname "$stub")"
  finish "a runner parks a HUMAN_NEEDED, FAILED_AFTER_FIX_ROUND or BLOCKED_DEV issue and goes on to the next one that can move, skips an issue that depends on a parked one, and halts only when none can move — while NO_VERDICT, LEG_ABORTED and PARK_UNVERIFIED still halt at once, and a landing whose POST_MERGE_GATE read FAIL halts (UNRUNNABLE does not), in both runners ($n drive(s), nothing dispatched)"
}

# CASE — a reviewer that reports a PRECONDITION FAILURE has a legal reply, and it is NO_VERDICT.
#
# MANUAL step 6: a gate that could not run, or an AC naming a gate the tree does not hold,
# leaves no verdict to issue. The runtime retries a structured-output agent until its reply
# validates, so a required `verdict` would force the reviewer to invent a token. Each QA and
# park schema carries an OPTIONAL `precondition_failure`, `verdict` is not required, and a
# reply naming one is NO_VERDICT whatever token came with it.
#
# TWO ARMS. (1) The schemas, read off the agent() calls the runner really makes: `verdict` is NOT
# required, `precondition_failure` IS declared, and `verdict` is still exactly VERDICTS — the field is
# separate so the ratified vocabulary does not grow. (2) The routing, driven. CONTROL rows keep a real
# FAIL-twice, a PASS, a park PASS, and a PASS beside an EMPTY precondition_failure (models fill optional
# strings with "", and a blank must not halt a run) on their old outcomes.
#
# THE STUB DOES NOT FILL OPTIONAL FIELDS. A stub that fills every declared property would send
# precondition_failure: 'stub' on every reply and turn every row into NO_VERDICT; it skips a property
# that is not required and whose description begins "OPTIONAL." — the schemas' own convention.
case_runner_precondition_failure_has_a_reply() {
  cf_reset
  local wf="$REAL_REPO_ROOT/.claude/workflows" stub got want f args name park script n=0 sch
  [ -d "$wf" ] || _fixture_die "case_runner_precondition_failure_has_a_reply: no .claude/workflows/ in the published kit at $REAL_REPO_ROOT"
  command -v node >/dev/null 2>&1 || { skp "a precondition failure has a legal reply, and it is NO_VERDICT" "node absent"; return; }

  stub="$(mktemp -d)/drive.mjs"; _scratch_register "${stub%/*}"
  cat > "$stub" <<'STUBEOF'
import fs from 'node:fs'
const [file, argsJson, scriptJson, mode] = process.argv.slice(2)
const script = JSON.parse(scriptJson)
const src = fs.readFileSync(file, 'utf8').replace(/^export const meta/m, 'const meta')
const stubFor = (schema) => {
  const o = {}
  for (const [k, v] of Object.entries((schema && schema.properties) || {})) {
    if (!((schema.required || []).includes(k)) && /^OPTIONAL\./.test(v.description || '')) continue
    if (v.enum) o[k] = v.enum[0]
    else if (v.type === 'array') o[k] = k === 'observed' ? [{ claim: 'stub', command: 'stub', output: 'stub' }] : []
    else if (v.type === 'integer' || v.type === 'number') o[k] = 0
    else if (v.type === 'boolean') o[k] = true
    else if (v.type === 'object') o[k] = {}
    else o[k] = 'stub'
  }
  return o
}
const has = (k) => Object.prototype.hasOwnProperty.call(script, k)
const seen = {}
const agent = async (prompt, opts) => {
  opts = opts || {}
  const label = String(opts.label || ''), pre = label.split(':')[0]
  if (opts.schema && /qa/.test(pre)) seen[pre.replace(/2$/, '')] = opts.schema
  const key = has(label) ? label : (has(pre) ? pre : null)
  if (key !== null) {
    const v = script[key]
    if (v === null) return null
    const o = Object.assign(stubFor(opts.schema), v)
    for (const k of (v.__omit || [])) delete o[k]
    delete o.__omit
    return o
  }
  return opts.schema ? stubFor(opts.schema) : 'stub'
}
const parallel = async (t) => Promise.all(t.map(async (f) => { try { return await f() } catch (e) { return null } }))
const pipeline = async (items, ...stages) => Promise.all(items.map(async (it, i) => { let acc = it; for (const s of stages) acc = await s(acc, it, i); return acc }))
const body = new Function('agent', 'parallel', 'pipeline', 'phase', 'log', 'args', 'budget', 'return (async () => { ' + src + ' })()')
try {
  const r = await body(agent, parallel, pipeline, () => {}, () => {}, JSON.parse(argsJson), { total: null, spent: () => 0, remaining: () => Infinity })
  if (mode === 'schemas') {
    for (const [leg, s] of Object.entries(seen)) {
      const req = (s.required || []).includes('verdict') ? 'verdict-required' : 'verdict-optional'
      const pf = (s.properties || {}).precondition_failure ? 'pf-declared' : 'pf-absent'
      const en = JSON.stringify(((s.properties || {}).verdict || {}).enum || [])
      console.log(leg + ' ' + req + ' ' + pf + ' ' + en)
    }
  } else {
    console.log(String(r && r.halted) + '|' + ((r && r.results) || []).map(x => x.id + '=' + (x.outcome || '?')).join(','))
  }
} catch (e) { console.log('REJECTED:' + String((e && e.message) || e)) }
STUBEOF

  local base='"id":"ZZ-1","branch":"b","title":"t","devModel":"opus","devEffort":"high","qaModel":"opus","qaEffort":"high"'
  local wv=',"worktreeMode":"self","phase":"Wave1","restartNote":"n"'
  _pf_args() { case "$1" in
      tranche-runner.js) printf '{"repo":"/tmp/x","issues":[{%s,"parkable":%s}]}' "$base" "$2" ;;
      *)                 printf '{"repo":"/tmp/x","wave1":[{%s%s,"parkable":%s}]}' "$base" "$wv" "$2" ;;
    esac; }

  # ARM 1 — the schemas the runners actually hand to agent(), QA and park, in both runners.
  for f in tranche-runner.js wave-runner.js; do
    [ -f "$wf/$f" ] || { cf "$f not found in $wf"; continue; }
    sch="$(node "$stub" "$wf/$f" "$(_pf_args "$f" false)" '{}' schemas; node "$stub" "$wf/$f" "$(_pf_args "$f" true)" '{"dev":{"status":"blocked"}}' schemas)"
    for leg in qa park-qa; do
      got="$(printf '%s\n' "$sch" | grep "^$leg " | head -1)"
      [ -n "$got" ] || { cf "$f: no $leg schema was seen — the drive did not reach that leg, so the schema arm checked nothing"; continue; }
      case "$got" in *verdict-required*) cf "$f $leg: verdict is still REQUIRED — a reviewer obeying step 6 has no legal reply" ;; esac
      case "$got" in *pf-absent*) cf "$f $leg: no precondition_failure property — nowhere to say that no verdict was possible" ;; esac
      case "$got" in *'["PASS","PASS_AC_CORRECTED","FAIL_AC","FAIL_REGRESSION","HUMAN_NEEDED"]'*) ;; *) cf "$f $leg: the verdict enum is not exactly the five ratified tokens (HUMAN_NEEDED is QA's 'cannot verify', a verdict) — a precondition failure must be a separate field, never a further token: [$got]" ;; esac
      n=$(( n + 1 ))
    done
  done

  # ARM 2 — routing. runner | row | parkable | agent script | expected "halted|outcomes"
  while IFS='|' read -r f name park script want_h want_o; do
    [ -n "$f" ] || continue
    [ -f "$wf/$f" ] || continue
    got="$(node "$stub" "$wf/$f" "$(_pf_args "$f" "$park")" "$script" 2>&1)"; n=$(( n + 1 ))
    want="$want_h|$want_o"
    [ "$got" = "$want" ] || cf "$f [$name]: expected '$want', got '$got'"
  done <<'ROWS'
tranche-runner.js|precondition + invented FAIL|false|{"qa":{"precondition_failure":"gate X could not run","verdict":"FAIL_AC"}}|ZZ-1|ZZ-1=NO_VERDICT
wave-runner.js|precondition + invented FAIL|false|{"qa":{"precondition_failure":"gate X could not run","verdict":"FAIL_AC"}}|wave1|ZZ-1=NO_VERDICT
tranche-runner.js|precondition + invented PASS|false|{"qa":{"precondition_failure":"gate X could not run","verdict":"PASS"}}|ZZ-1|ZZ-1=NO_VERDICT
wave-runner.js|precondition + invented PASS|false|{"qa":{"precondition_failure":"gate X could not run","verdict":"PASS"}}|wave1|ZZ-1=NO_VERDICT
tranche-runner.js|precondition, verdict omitted|false|{"qa":{"precondition_failure":"gate X could not run","__omit":["verdict"]}}|ZZ-1|ZZ-1=NO_VERDICT
wave-runner.js|precondition, verdict omitted|false|{"qa":{"precondition_failure":"gate X could not run","__omit":["verdict"]}}|wave1|ZZ-1=NO_VERDICT
tranche-runner.js|park precondition + FAIL|true|{"dev":{"status":"blocked"},"park-qa":{"precondition_failure":"check-board.sh could not run","verdict":"FAIL_AC"}}|ZZ-1|ZZ-1=NO_VERDICT
wave-runner.js|park precondition + FAIL|true|{"dev":{"status":"blocked"},"park-qa":{"precondition_failure":"check-board.sh could not run","verdict":"FAIL_AC"}}|wave1|ZZ-1=NO_VERDICT
tranche-runner.js|park precondition + PASS|true|{"dev":{"status":"blocked"},"park-qa":{"precondition_failure":"check-board.sh could not run","verdict":"PASS"}}|ZZ-1|ZZ-1=NO_VERDICT
wave-runner.js|park precondition + PASS|true|{"dev":{"status":"blocked"},"park-qa":{"precondition_failure":"check-board.sh could not run","verdict":"PASS"}}|wave1|ZZ-1=NO_VERDICT
tranche-runner.js|CONTROL: FAIL twice|false|{"qa":{"verdict":"FAIL_AC"},"qa2":{"verdict":"FAIL_REGRESSION"}}|ZZ-1|ZZ-1=FAILED_AFTER_FIX_ROUND
wave-runner.js|CONTROL: FAIL twice|false|{"qa":{"verdict":"FAIL_AC"},"qa2":{"verdict":"FAIL_REGRESSION"}}|wave1|ZZ-1=FAILED_AFTER_FIX_ROUND
tranche-runner.js|FAIL, fix Dev blocked, no second QA|true|{"qa":{"verdict":"FAIL_AC"},"dev-fix":{"status":"blocked"}}|ZZ-1|ZZ-1=FAILED_AFTER_FIX_ROUND
wave-runner.js|FAIL, fix Dev blocked, no second QA|true|{"qa":{"verdict":"FAIL_AC"},"dev-fix":{"status":"blocked"}}|wave1|ZZ-1=FAILED_AFTER_FIX_ROUND
tranche-runner.js|CONTROL: PASS|false|{}|null|ZZ-1=LANDED
wave-runner.js|CONTROL: PASS|false|{}|null|ZZ-1=LANDED
tranche-runner.js|CONTROL: PASS beside an EMPTY precondition_failure|false|{"qa":{"precondition_failure":"","verdict":"PASS"}}|null|ZZ-1=LANDED
wave-runner.js|CONTROL: PASS beside an EMPTY precondition_failure|false|{"qa":{"precondition_failure":"","verdict":"PASS"}}|null|ZZ-1=LANDED
tranche-runner.js|CONTROL: park PASS|true|{"dev":{"status":"blocked"},"park-qa":{"verdict":"PASS"}}|null|ZZ-1=PARKED_OK
wave-runner.js|CONTROL: park PASS|true|{"dev":{"status":"blocked"},"park-qa":{"verdict":"PASS"}}|null|ZZ-1=PARKED_OK
ROWS
  unset -f _pf_args

  rm -rf "$(dirname "$stub")"
  finish "both runners' QA and park schemas let a reviewer report a precondition failure instead of inventing a verdict — verdict not required, precondition_failure declared, the enum exactly the five ratified tokens — and such a reply is NO_VERDICT whatever token came with it, while a real FAIL, a PASS, a park PASS and a PASS beside an empty string keep their outcomes ($n check(s), nothing dispatched)"
}

# CASE — every record a runner returns carries each leg's free text, SUCCESS INCLUDED.
#
# Every record carries `leg_notes`: one entry per leg that replied, in call order, on the
# success paths too, where a leg's caveats and premise_refuted would otherwise be lost.
#
# MARKERS ARE READ FROM `leg_notes` ONLY, not from the whole record: the failure paths already carried
# the raw `dev`/`qa`/`park` objects, so a whole-record search would be green on them without the fix.
# Rows cover success (LANDED, LAND_READY, PARKED_OK), failure (FAILED_AFTER_FIX_ROUND, with BOTH Dev
# replies — nothing earlier is overwritten), and a thrown QA leg (the Dev leg before it keeps its
# entry). The CONTROL row: an EMPTY free-text field adds nothing, so a filler cannot pose as a note.
#
# THE STUB DOES NOT FILL OPTIONAL FIELDS (a property not required whose description begins
# "OPTIONAL."), or every reply would carry precondition_failure: 'stub' and every review would halt.
case_runner_returns_leg_notes_on_every_outcome() {
  cf_reset
  local wf="$REAL_REPO_ROOT/.claude/workflows" stub got want f args name park script n=0
  [ -d "$wf" ] || _fixture_die "case_runner_returns_leg_notes_on_every_outcome: no .claude/workflows/ in the published kit at $REAL_REPO_ROOT"
  command -v node >/dev/null 2>&1 || { skp "every runner record carries its legs' free text" "node absent"; return; }

  stub="$(mktemp -d)/drive.mjs"; _scratch_register "${stub%/*}"
  cat > "$stub" <<'STUBEOF'
import fs from 'node:fs'
const [file, argsJson, scriptJson] = process.argv.slice(2)
const script = JSON.parse(scriptJson)
const src = fs.readFileSync(file, 'utf8').replace(/^export const meta/m, 'const meta')
const stubFor = (schema) => {
  const o = {}
  for (const [k, v] of Object.entries((schema && schema.properties) || {})) {
    if (!((schema.required || []).includes(k)) && /^OPTIONAL\./.test(v.description || '')) continue
    if (v.enum) o[k] = v.enum[0]
    else if (v.type === 'array') o[k] = k === 'observed' ? [{ claim: 'stub', command: 'stub', output: 'stub' }] : []
    else if (v.type === 'integer' || v.type === 'number') o[k] = 0
    else if (v.type === 'boolean') o[k] = true
    else if (v.type === 'object') o[k] = {}
    else o[k] = 'stub'
  }
  return o
}
const has = (k) => Object.prototype.hasOwnProperty.call(script, k)
const agent = async (prompt, opts) => {
  opts = opts || {}
  const label = String(opts.label || ''), pre = label.split(':')[0]
  const key = has(label) ? label : (has(pre) ? pre : null)
  if (key !== null) {
    const v = script[key]
    if (v === null) return null
    if (v === 'THROW') throw new Error('budget ceiling reached')
    const o = Object.assign(stubFor(opts.schema), v)
    for (const k of (v.__omit || [])) delete o[k]
    delete o.__omit
    return o
  }
  return opts.schema ? stubFor(opts.schema) : 'stub'
}
const parallel = async (t) => Promise.all(t.map(async (f) => { try { return await f() } catch (e) { return null } }))
const pipeline = async (items, ...stages) => Promise.all(items.map(async (it, i) => { let acc = it; for (const s of stages) acc = await s(acc, it, i); return acc }))
const body = new Function('agent', 'parallel', 'pipeline', 'phase', 'log', 'args', 'budget', 'return (async () => { ' + src + ' })()')
try {
  const r = await body(agent, parallel, pipeline, () => {}, () => {}, JSON.parse(argsJson), { total: null, spent: () => 0, remaining: () => Infinity })
  const marks = ['MARK-DEV-SUMMARY', 'MARK-DEV-DEVIATIONS', 'MARK-REVIEW-NOTES', 'MARK-PREMISE', 'MARK-FIX-SUMMARY']
  console.log(((r && r.results) || []).filter(x => x.outcome).map(x => x.outcome + '[' + marks.filter(m => JSON.stringify(x.leg_notes || []).includes(m)).map(m => m.replace('MARK-', '')).join(',') + ']' + (Array.isArray(x.leg_notes) ? '' : '(no leg_notes)')).join(' '))
} catch (e) { console.log('REJECTED:' + String((e && e.message) || e)) }
STUBEOF

  local base='"id":"ZZ-1","branch":"b","title":"t","devModel":"opus","devEffort":"high","qaModel":"opus","qaEffort":"high"'
  local wv=',"worktreeMode":"self","phase":"Wave1","restartNote":"n"'
  local D='"summary":"built MARK-DEV-SUMMARY","deviations":"MARK-DEV-DEVIATIONS"'
  _ln_args() { case "$1" in
      tranche-runner.js) printf '{"repo":"/tmp/x","issues":[{%s,"parkable":%s}]}' "$base" "$2" ;;
      *)                 printf '{"repo":"/tmp/x","wave1":[{%s%s,"parkable":%s}]}' "$base" "$wv" "$2" ;;
    esac; }

  # row | parkable | agent script (@D@ = a Dev reply's marked free text) | expected, both runners
  while IFS='|' read -r name park script want; do
    [ -n "$name" ] || continue
    script="$(printf '%s' "$script" | sed "s/@D@/$D/g")"
    for f in tranche-runner.js wave-runner.js; do
      [ -f "$wf/$f" ] || { cf "$f not found in $wf"; continue; }
      got="$(node "$stub" "$wf/$f" "$(_ln_args "$f" "$park")" "$script" 2>&1)"; n=$(( n + 1 ))
      [ "$got" = "$want" ] || cf "$f [$name]: expected '$want', got '$got'"
    done
  done <<'ROWS'
LANDED|false|{"dev":{@D@},"qa":{"verdict":"PASS","landing":"landed","notes":"MARK-REVIEW-NOTES","premise_refuted":"MARK-PREMISE"}}|LANDED[DEV-SUMMARY,DEV-DEVIATIONS,REVIEW-NOTES,PREMISE]
LAND_READY|false|{"dev":{@D@},"qa":{"verdict":"PASS","landing":"deferred","notes":"MARK-REVIEW-NOTES"}}|LAND_READY[DEV-SUMMARY,DEV-DEVIATIONS,REVIEW-NOTES]
PARKED_OK|true|{"dev":{"status":"blocked",@D@},"park-qa":{"verdict":"PASS","notes":"MARK-REVIEW-NOTES"}}|PARKED_OK[DEV-SUMMARY,DEV-DEVIATIONS,REVIEW-NOTES]
FAIL, fix, FAIL — both Dev replies kept|false|{"dev":{@D@},"dev-fix":{"summary":"MARK-FIX-SUMMARY"},"qa":{"verdict":"FAIL_AC"},"qa2":{"verdict":"FAIL_AC","notes":"MARK-REVIEW-NOTES"}}|FAILED_AFTER_FIX_ROUND[DEV-SUMMARY,DEV-DEVIATIONS,REVIEW-NOTES,FIX-SUMMARY]
QA throws — the Dev entry before it kept|false|{"dev":{@D@},"qa":"THROW"}|LEG_ABORTED[DEV-SUMMARY,DEV-DEVIATIONS]
CONTROL: empty free text adds nothing|false|{"dev":{"summary":"","deviations":""},"qa":{"verdict":"PASS","landing":"landed","notes":""}}|LANDED[]
ROWS
  unset -f _ln_args

  rm -rf "$(dirname "$stub")"
  finish "every record both runners return carries each leg's free text as leg_notes — on LANDED, LAND_READY and PARKED_OK as well as on failures and a thrown leg — in call order, with nothing overwritten and no entry for an empty field ($n drive(s), nothing dispatched)"
}

# =============================================================================
# THE LEG-REPORT CONTRACT: ONE AUTHORING SITE, EVERY SCHEMA CARRIES IT, EVERY CONSUMER CITES IT
# =============================================================================
# process/MANUAL.md § The leg-report contract types a leg's claims (observed / inferred /
# not_checked) and bars a waiting report (children). Each runner schema declares the four fields
# AND requires them, so a leg that omits one is rejected by the schema the Workflow tool enforces;
# the verdict gate reads them; and everything that dispatches or consumes a leg points at the
# contract rather than restating it. Read statically, so this runs without Node; the driven
# arm is case_runner_promotes_only_observed_verdicts.
#
# THE OPERAND IS THE CODE, NOT THE FILE: comments are stripped before the gate lookup, because the
# runners' comments name the guard and a plain grep would still match the prose with the guard
# ablated. Both arms carry a control that a copy with the guard removed goes red.
_report_fields_missing() {   # <runner file> -> one "SCHEMA lacks field (prop|required)" per line
  local ex sch want
  ex="$(mktemp)"
  awk -f <(_schema_extract_awk) "$1" > "$ex"
  for sch in DEV_SCHEMA QA_SCHEMA PARK_SCHEMA; do
    for want in observed inferred not_checked children; do
      grep -qxF "$sch|prop|$want" "$ex" || echo "$sch does not declare $want"
      grep -qxF "$sch|req|$want" "$ex"  || echo "$sch does not require $want"
    done
  done
  rm -f "$ex"
}
_promotion_guard_present() {   # <runner file>: 0 when the verdict gate demands an OBSERVED claim and a settled leg
  local code; code="$(sed 's://.*::' "$1")"
  printf '%s\n' "$code" | grep -F 'const formedVerdict = r => !!r && settled(r)' >/dev/null \
    && printf '%s\n' "$code" | grep -F '!(isPass(r.verdict) && !hasObserved(r))' >/dev/null \
    && printf '%s\n' "$code" | grep -F 'const devAnswered = d => !!d && settled(d)' >/dev/null
}

case_leg_report_contract_is_in_every_schema() {
  cf_reset
  make_sandbox

  local f lab found=0 miss ch abl ctl="$SB_TMP/ctl"
  mkdir -p "$ctl"
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    lab="$(basename "$f")"; found=$(( found + 1 ))
    miss="$(_report_fields_missing "$f")"
    [ -z "$miss" ] || cf "$lab: $(printf '%s' "$miss" | tr '\n' ';') — a leg could report without typing its claims or without saying it is done waiting"
    ch="$(sed -n "s/^const CHILDREN = \[\(.*\)\]/\1/p" "$f")"
    [ "$ch" = "'none', 'all_returned'" ] \
      || cf "$lab: CHILDREN is [$ch], not exactly 'none', 'all_returned' — a third value would give a waiting leg a legal report"
    _promotion_guard_present "$f" \
      || cf "$lab: the verdict gate no longer requires an OBSERVED claim for a PASS and a settled leg (formedVerdict / devAnswered) — a PASS with nothing observed would be promoted"
    # CONTROL 1: the field audit must go red on a copy that stops requiring `children`.
    abl="$ctl/$lab.req"; sed "s/, 'not_checked', 'children'\]/, 'not_checked']/" "$f" > "$abl"
    if cmp -s "$f" "$abl"; then cf "$lab: (control) the required-list ablation did not take — the field audit proves nothing"
    else [ -n "$(_report_fields_missing "$abl")" ] || cf "$lab: (control) a copy that no longer requires children passed the field audit"; fi
    # CONTROL 2: the gate lookup must go red on a copy without the OBSERVED demand.
    abl="$ctl/$lab.gate"; sed 's/ && !(isPass(r.verdict) && !hasObserved(r))//' "$f" > "$abl"
    if cmp -s "$f" "$abl"; then cf "$lab: (control) the promotion-guard ablation did not take — the gate lookup proves nothing"
    else ! _promotion_guard_present "$abl" || cf "$lab: (control) a copy with the OBSERVED demand removed passed the gate lookup"; fi
  done <<EOF
$(_shipped_runners)
EOF
  [ "$found" -eq 2 ] || cf "expected exactly 2 shipped runners, found $found — the audit needs both"

  # THE AUTHORITY: MANUAL's section names the four fields and the outcome a PASS without evidence takes.
  local man="$REAL_REPO_ROOT/process/MANUAL.md" sec fld
  if [ -f "$man" ]; then
    sec="$(awk '/^### The leg-report contract/ { on = 1; next } on && /^### / { exit } on' "$man")"
    [ -n "$sec" ] || cf "process/MANUAL.md has no '### The leg-report contract' section — the authoring site every projection cites"
    for fld in observed inferred not_checked children NO_VERDICT; do
      printf '%s\n' "$sec" | grep -F "$fld" >/dev/null || cf "MANUAL's leg-report contract section does not mention $fld"
    done
  else
    cf "process/MANUAL.md is absent — the contract's authoring site"
  fi

  # THE CONSUMERS CITE THE CONTRACT; none restates it. Every leaf-worker definition, the
  # orchestrate skill, the orchestrator role doc and the orchestration doctrine.
  local d nd=0 g
  for d in "$REAL_REPO_ROOT/_claude/agents" "$REAL_REPO_ROOT/.claude/agents"; do
    [ -d "$d" ] || continue
    for f in "$d"/*.md; do
      [ -f "$f" ] || continue
      nd=$(( nd + 1 ))
      grep -qF 'leg-report contract' "$f" || cf "$(basename "$f") does not point at the leg-report contract — a worker dispatched on this definition is never told how to type its report"
    done
  done
  [ "$nd" -ge 5 ] || cf "only $nd leaf-worker definition(s) were read — expected at least 5; the glob stopped matching"
  for g in "_claude/skills/orchestrate/SKILL.md" ".claude/skills/orchestrate/SKILL.md" "_claude/roles/orchestrator.md" ".claude/roles/orchestrator.md" "process/doctrine/orchestration.md"; do
    [ -f "$REAL_REPO_ROOT/$g" ] || continue
    grep -qF 'leg-report contract' "$REAL_REPO_ROOT/$g" || cf "$g does not cite the leg-report contract"
  done

  finish "the leg-report contract has one authoring site (MANUAL) and both runners' DEV/QA/PARK schemas declare AND require observed/inferred/not_checked/children, a PASS needs an OBSERVED claim, a waiting leg is not settled, and $nd leaf-worker definitions plus the orchestrate skill, role doc and doctrine cite it — each lookup ablation-proven"
  teardown
}

# CASE — a verdict is promoted only when OBSERVED evidence backs it, and a leg that is still waiting
# on a child has reported nothing.
#
# A PASS whose `observed` list is empty, absent, or holds only claims without their proof is NO_VERDICT
# (MANUAL step 6: a PASS is every AC passing WITH evidence, so a PASS with none formed no verdict), for
# the issue review and the park review alike; a FAIL is not held to it (a bounce spends a fix round and
# promotes nothing). A reply whose `children` is not a settled value is no report at all: NO_VERDICT for
# a review leg, LEG_ABORTED for a Dev leg. CONTROL rows hold the neighbours still, and one row reads the
# claim back out of `leg_notes`, where the Orchestrator finds it.
#
# THE STUB FILLS `observed` WITH ONE WELL-FORMED CLAIM (the other drive cases rely on it), so a row that
# wants it empty, absent or malformed says so. NOTHING IS DISPATCHED.
case_runner_promotes_only_observed_verdicts() {
  cf_reset
  local wf="$REAL_REPO_ROOT/.claude/workflows" stub got want f args name park script n=0
  [ -d "$wf" ] || _fixture_die "case_runner_promotes_only_observed_verdicts: no .claude/workflows/ in the published kit at $REAL_REPO_ROOT"
  command -v node >/dev/null 2>&1 || { skp "a verdict is promoted only when OBSERVED evidence backs it" "node absent"; return; }

  stub="$(mktemp -d)/drive.mjs"; _scratch_register "${stub%/*}"
  cat > "$stub" <<'STUBEOF'
import fs from 'node:fs'
const [file, argsJson, scriptJson] = process.argv.slice(2)
const script = JSON.parse(scriptJson)
const src = fs.readFileSync(file, 'utf8').replace(/^export const meta/m, 'const meta')
const stubFor = (schema) => {
  const o = {}
  for (const [k, v] of Object.entries((schema && schema.properties) || {})) {
    if (!((schema.required || []).includes(k)) && /^OPTIONAL\./.test(v.description || '')) continue
    if (v.enum) o[k] = v.enum[0]
    else if (v.type === 'array') o[k] = k === 'observed' ? [{ claim: 'stub', command: 'stub', output: 'stub' }] : []
    else if (v.type === 'integer' || v.type === 'number') o[k] = 0
    else if (v.type === 'boolean') o[k] = true
    else if (v.type === 'object') o[k] = {}
    else o[k] = 'stub'
  }
  return o
}
const has = (k) => Object.prototype.hasOwnProperty.call(script, k)
const agent = async (prompt, opts) => {
  opts = opts || {}
  const label = String(opts.label || ''), pre = label.split(':')[0]
  const key = has(label) ? label : (has(pre) ? pre : null)
  if (key !== null) {
    const v = script[key]
    if (v === null) return null
    const o = Object.assign(stubFor(opts.schema), v)
    for (const k of (v.__omit || [])) delete o[k]
    delete o.__omit
    return o
  }
  return opts.schema ? stubFor(opts.schema) : 'stub'
}
const parallel = async (t) => Promise.all(t.map(async (f) => { try { return await f() } catch (e) { return null } }))
const pipeline = async (items, ...stages) => Promise.all(items.map(async (it, i) => { let acc = it; for (const s of stages) acc = await s(acc, it, i); return acc }))
const body = new Function('agent', 'parallel', 'pipeline', 'phase', 'log', 'args', 'budget', 'return (async () => { ' + src + ' })()')
try {
  const r = await body(agent, parallel, pipeline, () => {}, () => {}, JSON.parse(argsJson), { total: null, spent: () => 0, remaining: () => Infinity })
  console.log(((r && r.results) || []).map(x => x.id + '=' + (x.outcome || '?') + (JSON.stringify(x.leg_notes || []).includes('MARK-OBS') ? '+claim' : '')).join(','))
} catch (e) { console.log('REJECTED:' + String((e && e.message) || e)) }
STUBEOF

  local base='"id":"ZZ-1","branch":"b","title":"t","devModel":"opus","devEffort":"high","qaModel":"opus","qaEffort":"high"'
  local wv=',"worktreeMode":"self","phase":"Wave1","restartNote":"n"'
  _po_args() { case "$1" in
      tranche-runner.js) printf '{"repo":"/tmp/x","issues":[{%s,"parkable":%s}]}' "$base" "$2" ;;
      *)                 printf '{"repo":"/tmp/x","wave1":[{%s%s,"parkable":%s}]}' "$base" "$wv" "$2" ;;
    esac; }

  # row | parkable | agent script | expected outcomes, both runners
  while IFS='|' read -r name park script want; do
    [ -n "$name" ] || continue
    for f in tranche-runner.js wave-runner.js; do
      [ -f "$wf/$f" ] || { cf "$f not found in $wf"; continue; }
      got="$(node "$stub" "$wf/$f" "$(_po_args "$f" "$park")" "$script" 2>&1)"; n=$(( n + 1 ))
      [ "$got" = "$want" ] || cf "$f [$name]: expected '$want', got '$got'"
    done
  done <<'ROWS'
PASS, observed empty|false|{"qa":{"observed":[]}}|ZZ-1=NO_VERDICT
PASS, observed absent|false|{"qa":{"__omit":["observed"]}}|ZZ-1=NO_VERDICT
PASS, a claim with no proof|false|{"qa":{"observed":[{"claim":"it works"}]}}|ZZ-1=NO_VERDICT
PASS, a command with no output|false|{"qa":{"observed":[{"claim":"c","command":"verify.sh"}]}}|ZZ-1=NO_VERDICT
PASS, blank command and output|false|{"qa":{"observed":[{"claim":"c","command":" ","output":" "}]}}|ZZ-1=NO_VERDICT
PASS, a path and quote with line 0|false|{"qa":{"observed":[{"claim":"c","path":"a.txt","line":0,"quote":"q"}]}}|ZZ-1=NO_VERDICT
PASS, only an inferred claim|false|{"qa":{"observed":[],"inferred":[{"claim":"it works","from":"the diff looked right"}]}}|ZZ-1=NO_VERDICT
PASS_AC_CORRECTED, observed empty|false|{"qa":{"verdict":"PASS_AC_CORRECTED","observed":[]}}|ZZ-1=NO_VERDICT
FAIL, fix, second QA PASS with observed empty|false|{"qa":{"verdict":"FAIL_AC"},"qa2":{"observed":[]}}|ZZ-1=NO_VERDICT
park PASS, observed empty|true|{"dev":{"status":"blocked"},"park-qa":{"observed":[]}}|ZZ-1=NO_VERDICT
QA waiting on a child|false|{"qa":{"children":"awaiting"}}|ZZ-1=NO_VERDICT
QA children omitted|false|{"qa":{"__omit":["children"]}}|ZZ-1=NO_VERDICT
park review waiting on a child|true|{"dev":{"status":"blocked"},"park-qa":{"children":"awaiting"}}|ZZ-1=NO_VERDICT
Dev waiting on a child|false|{"dev":{"children":"awaiting"}}|ZZ-1=LEG_ABORTED
Dev children omitted|false|{"dev":{"__omit":["children"]}}|ZZ-1=LEG_ABORTED
CONTROL: PASS, command and output|false|{}|ZZ-1=LANDED
CONTROL: PASS, path line and quote|false|{"qa":{"observed":[{"claim":"c","path":"a.txt","line":3,"quote":"q"}]}}|ZZ-1=LANDED
CONTROL: PASS after a leg that dispatched and waited|false|{"qa":{"children":"all_returned"}}|ZZ-1=LANDED
CONTROL: PASS, deferred landing|false|{"qa":{"landing":"deferred"}}|ZZ-1=LAND_READY
CONTROL: FAIL twice, observed empty|false|{"qa":{"verdict":"FAIL_AC","observed":[]},"qa2":{"verdict":"FAIL_REGRESSION","observed":[]}}|ZZ-1=FAILED_AFTER_FIX_ROUND
CONTROL: park PASS|true|{"dev":{"status":"blocked"},"park-qa":{}}|ZZ-1=PARKED_OK
CONTROL: Dev blocked, unparkable|false|{"dev":{"status":"blocked"}}|ZZ-1=BLOCKED_DEV
the claim is readable from leg_notes|false|{"qa":{"observed":[{"claim":"MARK-OBS","command":"c","output":"o"}]}}|ZZ-1=LANDED+claim
ROWS
  unset -f _po_args

  rm -rf "$(dirname "$stub")"
  finish "in both runners a PASS (and a park PASS) with no well-formed OBSERVED claim is NO_VERDICT, a leg that reports children other than none/all_returned has reported nothing (NO_VERDICT for a review, LEG_ABORTED for Dev), a FAIL is not held to it, and the claims reach leg_notes — while a PASS with a command and output or a path, line and quote keeps its outcome ($n drive(s), nothing dispatched)"
}

# _runner_record_stub <path> — a driver that dispatches nothing and prints each agent() call it
# receives: `<label> <agentType|-> <model|-> <effort|->` (`<label> <phase|->` with RECORD_PHASE set), or, given a
# label prefix as the third argument, the prompts of the calls under it.
_runner_record_stub() {
  cat > "$1" <<'STUBEOF'
import fs from 'node:fs'
const [file, argsJson, want] = process.argv.slice(2)
const src = fs.readFileSync(file, 'utf8').replace(/^export const meta/m, 'const meta')
const stubFor = (schema) => {
  const o = {}
  for (const [k, v] of Object.entries((schema && schema.properties) || {})) {
    if (!((schema.required || []).includes(k)) && /^OPTIONAL\./.test(v.description || '')) continue
    if (v.enum) o[k] = v.enum[0]
    else if (v.type === 'array') o[k] = k === 'observed' ? [{ claim: 'stub', command: 'stub', output: 'stub' }] : []
    else if (v.type === 'integer' || v.type === 'number') o[k] = 0
    else if (v.type === 'boolean') o[k] = true
    else if (v.type === 'object') o[k] = {}
    else o[k] = 'stub'
  }
  return o
}
const seen = []
const agent = async (prompt, opts) => { seen.push([prompt, opts || {}]); return opts && opts.schema ? stubFor(opts.schema) : 'stub' }
const parallel = async (t) => Promise.all(t.map((f) => f()))
const pipeline = async (items, ...stages) => Promise.all(items.map(async (it, i) => { let acc = it; for (const s of stages) acc = await s(acc, it, i); return acc }))
const body = new Function('agent', 'parallel', 'pipeline', 'phase', 'log', 'args', 'budget', 'return (async () => { ' + src + ' })()')
try {
  await body(agent, parallel, pipeline, () => {}, () => {}, JSON.parse(argsJson), { total: null, spent: () => 0, remaining: () => Infinity })
  for (const [p, o] of seen) {
    if (want) { if (String(o.label).startsWith(want)) console.log(p) }
    else if (process.env.RECORD_PHASE) console.log([o.label, o.phase ?? '-'].join(' '))
    else console.log([o.label, o.agentType ?? '-', o.model ?? '-', o.effort ?? '-'].join(' '))
  }
} catch (e) { console.log('THREW:' + String((e && e.message) || e)) }
STUBEOF
}

# CASE — a leg that names a .claude/agents/ type keeps that type's frontmatter pin.
#
# A runner that sends the run default on every call would leave a typed leg never running on its
# pin (a worker definition's `effort:` or `model:`) unless the issue repeated it. The CONTROL rows hold the neighbours: an untyped
# leg still gets the defaults (never undefined), and a typed leg's explicit value still overrides.
case_runner_typed_leg_keeps_its_frontmatter_pin() {
  cf_reset
  local wf="$REAL_REPO_ROOT/.claude/workflows" stub f name fields want got args n=0
  [ -d "$wf" ] || _fixture_die "case_runner_typed_leg_keeps_its_frontmatter_pin: no .claude/workflows/ in the published kit at $REAL_REPO_ROOT"
  command -v node >/dev/null 2>&1 || { skp "a typed leg keeps its frontmatter pin" "node absent"; return; }
  stub="$(mktemp -d)/drive.mjs"; _scratch_register "${stub%/*}"; _runner_record_stub "$stub"
  # THE RUN DEFAULTS ARE WRITTEN, NOT INHERITED: a tree that used set-models.sh carries other ones.
  # The runners are driven from a copy whose defaults this case sets, and the CONTROL row reads them.
  local live="$wf"; wf="$(dirname "$stub")/wf"; mkdir -p "$wf"
  for f in tranche-runner.js wave-runner.js; do
    cp "$live/$f" "$wf/$f"; _set_runner_defaults "$wf/$f" ctl-model ctl-effort
  done
  # row | issue fields | the first dev call's `<agentType> <model> <effort>`, both runners
  while IFS='|' read -r name fields want; do
    [ -n "$name" ] || continue
    for f in tranche-runner.js wave-runner.js; do
      case "$f" in
        tranche-runner.js) args="{\"repo\":\"/tmp/x\",\"issues\":[{\"id\":\"ZZ-1\",\"branch\":\"b\",\"title\":\"t\"$fields}]}" ;;
        *)                 args="{\"repo\":\"/tmp/x\",\"wave1\":[{\"id\":\"ZZ-1\",\"branch\":\"b\",\"title\":\"t\"$fields}]}" ;;
      esac
      got="$(node "$stub" "$wf/$f" "$args" 2>&1 | sed -n 's/^dev:ZZ-1 //p' | head -1)"; n=$(( n + 1 ))
      [ "$got" = "$want" ] || cf "$f [$name]: expected '$want', got '$got'"
    done
  done <<'ROWS'
typed, nothing named: the frontmatter governs|,"devAgentType":"refactorer-worker"|refactorer-worker - -
typed, effort named: only that is sent|,"devAgentType":"refactorer-worker","devEffort":"medium"|refactorer-worker - medium
CONTROL: typed, both named|,"devAgentType":"spike-worker","devModel":"opus","devEffort":"high"|spike-worker opus high
CONTROL: untyped gets the run defaults|,"devEffort":"high"|- ctl-model high
ROWS
  rm -rf "$(dirname "$stub")"
  finish "both runners send a typed leg only the model/effort its issue names, so the type's frontmatter pin governs the rest, while an untyped leg still gets the run defaults ($n drive(s), nothing dispatched)"
}

# CASE — wave-runner provisions every leg under the phase of the wave its issue sits in, and refuses an issue whose own
# phase names the other wave.
#
# The runner knows the wave (its WAVES table), so a caller-supplied per-issue phase is optional; left out, the legs
# still carry the wave's phase, and given, it must be that wave's title. Drives: no phase named (both waves), the
# right phase named (control), the other wave's phase named (refused by name before any agent runs).
case_wave_runner_provisions_each_leg_under_its_waves_phase_and_refuses_the_other_waves() {
  cf_reset
  local wf="$REAL_REPO_ROOT/.claude/workflows/wave-runner.js" stub base out line id want n=0 seen1=0 seen2=0
  [ -f "$wf" ] || _fixture_die "case_wave_runner_provisions_each_leg_under_its_waves_phase_and_refuses_the_other_waves: no wave-runner.js in the published kit at $REAL_REPO_ROOT"
  command -v node >/dev/null 2>&1 || { skp "wave-runner provisions each leg under its wave's phase" "node absent"; return; }
  stub="$(mktemp -d)/drive.mjs"; _scratch_register "${stub%/*}"; _runner_record_stub "$stub"
  base='"branch":"b","title":"t"'
  # (a) no phase named: every leg of ZZ-1 is under Wave1 and every leg of ZZ-2 under Wave2 (both waves must have run)
  out="$(RECORD_PHASE=1 node "$stub" "$wf" "{\"repo\":\"/tmp/x\",\"wave1\":[{\"id\":\"ZZ-1\",$base}],\"wave2\":[{\"id\":\"ZZ-2\",$base}]}" 2>&1)"
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    case "$line" in
      *ZZ-1\ *) id=ZZ-1; want=Wave1; seen1=1 ;;
      *ZZ-2\ *) id=ZZ-2; want=Wave2; seen2=1 ;;
      *) cf "(a) an unexpected line from the drive: $line"; continue ;;
    esac
    n=$(( n + 1 ))
    [ "${line##* }" = "$want" ] || cf "(a) with no phase named, a $id leg is provisioned under '${line##* }', not $want: $line"
  done <<EOF
$out
EOF
  { [ "$seen1" = 1 ] && [ "$seen2" = 1 ]; } || cf "(a) the drive reached no leg of one wave (wave1 seen=$seen1, wave2 seen=$seen2): $(printf '%s' "$out" | head -3 | tr '\n' '|' | cut -c1-200)"
  # (b) CONTROL: the right phase named is accepted and does not change what the legs carry
  out="$(RECORD_PHASE=1 node "$stub" "$wf" "{\"repo\":\"/tmp/x\",\"wave1\":[{\"id\":\"ZZ-1\",$base,\"phase\":\"Wave1\"}]}" 2>&1)"
  printf '%s\n' "$out" | grep '^dev:ZZ-1 Wave1$' >/dev/null || cf "(b) control: naming the wave's own phase changed what the Dev leg carries: $(printf '%s' "$out" | head -2 | tr '\n' '|' | cut -c1-200)"
  # (c) the other wave's phase named on a wave1 issue: refused by name, no agent runs
  out="$(RECORD_PHASE=1 node "$stub" "$wf" "{\"repo\":\"/tmp/x\",\"wave1\":[{\"id\":\"ZZ-1\",$base,\"phase\":\"Wave2\"}]}" 2>&1)"
  case "$out" in
    THREW:*phase*ZZ-1*) ;;
    *) cf "(c) a wave1 issue naming phase Wave2 was not refused by name (want THREW naming phase and ZZ-1): $(printf '%s' "$out" | head -2 | tr '\n' '|' | cut -c1-200)" ;;
  esac
  # (d) any other value is refused too: a value that is not its wave's title, e.g. W
  out="$(RECORD_PHASE=1 node "$stub" "$wf" "{\"repo\":\"/tmp/x\",\"wave1\":[{\"id\":\"ZZ-1\",$base,\"phase\":\"W\"}]}" 2>&1)"
  case "$out" in
    THREW:*phase*ZZ-1*) ;;
    *) cf "(d) a wave1 issue naming phase W (not its wave's title) was not refused by name: $(printf '%s' "$out" | head -2 | tr '\n' '|' | cut -c1-200)" ;;
  esac
  # ABLATION (i): the mismatch test made never-true must let the other wave's phase through, so (c) goes red.
  local abl="${stub%/*}/abl1-wave-runner.js"
  sed 's/it\.phase !== w\.phase/false/' "$wf" > "$abl"
  if cmp -s "$abl" "$wf"; then cf "(ablation i) 'it.phase !== w.phase' is not in wave-runner.js — re-anchor this case"
  else
    out="$(RECORD_PHASE=1 node "$stub" "$abl" "{\"repo\":\"/tmp/x\",\"wave1\":[{\"id\":\"ZZ-1\",$base,\"phase\":\"Wave2\"}]}" 2>&1)"
    case "$out" in THREW:*) cf "(ablation i) with the phase test removed the runner still refused the other wave's phase — the case cannot see the guard: $(printf '%s' "$out" | head -1 | cut -c1-160)" ;; esac
  fi
  # ABLATION (ii): the wave's phase not passed to runIssue must put the legs back under '-', so (a) goes red.
  abl="${stub%/*}/abl2-wave-runner.js"
  sed 's/runIssue(i, w\.phase)/runIssue(i)/' "$wf" > "$abl"
  if cmp -s "$abl" "$wf"; then cf "(ablation ii) 'runIssue(i, w.phase)' is not in wave-runner.js — re-anchor this case"
  else
    out="$(RECORD_PHASE=1 node "$stub" "$abl" "{\"repo\":\"/tmp/x\",\"wave1\":[{\"id\":\"ZZ-1\",$base}]}" 2>&1)"
    printf '%s\n' "$out" | grep '^dev:ZZ-1 Wave1$' >/dev/null && cf "(ablation ii) with runIssue given no phase the Dev leg was still provisioned under Wave1 — the case cannot see the fix: $(printf '%s' "$out" | head -1 | cut -c1-160)"
  fi
  rm -rf "$(dirname "$stub")"
  finish "wave-runner provisions each leg under its wave's phase whether or not the issue names one, accepts the wave's own title, and refuses the other wave's before any agent runs ($n leg(s) read)"
}

# CASE — each wave leg's brief tells it where it may switch branches, and nothing else.
#
# The brief every wave leg shares must not say "never run git checkout or git switch in the
# shared root" while the main-checkout leg's own steps create its branch and `git switch` there.
case_wave_brief_matches_the_legs_checkout() {
  cf_reset
  local wf="$REAL_REPO_ROOT/.claude/workflows/wave-runner.js" stub leg out
  [ -f "$wf" ] || _fixture_die "case_wave_brief_matches_the_legs_checkout: no wave-runner.js in the published kit at $REAL_REPO_ROOT"
  command -v node >/dev/null 2>&1 || { skp "each wave leg's brief matches its checkout" "node absent"; return; }
  stub="$(mktemp -d)/drive.mjs"; _scratch_register "${stub%/*}"; _runner_record_stub "$stub"
  local main='{"repo":"/tmp/x","wave1":[{"id":"ZZ-1","branch":"b","title":"t"}]}'
  local wt='{"repo":"/tmp/x","wave1":[{"id":"ZZ-1","branch":"b","title":"t","worktreeMode":"self"}]}'
  for leg in dev: qa:; do
    out="$(node "$stub" "$wf" "$main" "$leg" 2>&1)"
    [ -n "$out" ] || _fixture_die "case_wave_brief_matches_the_legs_checkout: no $leg prompt was composed."
    printf '%s\n' "$out" | grep -i 'your own worktree' >/dev/null \
      && cf "the main-checkout leg's $leg brief tells it to work in its own worktree"
  done
  out="$(node "$stub" "$wf" "$main" qa: 2>&1)"
  printf '%s\n' "$out" | grep -F 'git switch' >/dev/null \
    || cf "(control) the main-checkout QA brief no longer says how to check the branch out"
  out="$(node "$stub" "$wf" "$wt" dev: 2>&1)"
  printf '%s\n' "$out" | grep -iE 'never runs? git checkout or git switch in the (main checkout|shared root)' >/dev/null \
    || cf "(control) the worktree leg's brief no longer forbids switching in the main checkout"
  # The worktree QA leg reviews another leg's branch: it has no branch of its own to push.
  out="$(node "$stub" "$wf" "$wt" qa: 2>&1)"
  [ -n "$out" ] || _fixture_die "case_wave_brief_matches_the_legs_checkout: no worktree qa prompt was composed."
  printf '%s\n' "$out" | grep -F 'WORKTREE MODE' >/dev/null \
    || cf "(control) the worktree QA brief no longer carries WORKTREE MODE"
  printf '%s\n' "$out" | grep -iF 'Push your branch' >/dev/null \
    && cf "the worktree QA leg's brief tells it to push its branch, and a QA leg reviewing another's branch has nothing to push"
  # What the runner says about itself: the Dev log line and meta.description name the Dev leg's own working copy.
  grep -F 'main-checkout leg' "$wf" >/dev/null \
    && cf "the Dev leg's log line still labels a leg without worktreeMode a main-checkout leg, though a Dev leg on a code path runs in its own working copy (opts.isolation)"
  sed -n '/^  description:/p' "$wf" | grep -F 'opts.isolation' >/dev/null \
    || cf "meta.description does not say a Dev leg on a code path runs in its own working copy (opts.isolation), so it reads as if only the worktreeMode leg were isolated"
  rm -rf "$(dirname "$stub")"
  finish "wave-runner: the main-checkout leg is never told to work in its own worktree, and the worktree leg is still told never to switch in the main checkout"
}

# CASE — each runner refuses, by name and at 0 agents, an issue it could only brief with the word `undefined`.
#
# An issue with no id, no title or (off the docs path) no branch is refused by name before any brief says `git switch
# undefined` or moves an issue called undefined, and so is a bare string in the list. A guard that looks only for stray
# keys never asks what an issue LACKS. The controls hold the two shapes that must
# still run: a full issue, and a docs-path issue, which has no work branch.
case_runners_refuse_an_issue_with_no_id_title_or_branch() {
  cf_reset
  local wf="$REAL_REPO_ROOT/.claude/workflows" stub out r row what bad payload n=0 abl dir
  [ -d "$wf" ] || _fixture_die "case_runners_refuse_an_issue_with_no_id_title_or_branch: no .claude/workflows/ in the published kit at $REAL_REPO_ROOT"
  command -v node >/dev/null 2>&1 || { skp "each runner refuses an issue with no id, title or branch" "node absent"; return; }
  dir="$(mktemp -d)"; _scratch_register "$dir"; stub="$dir/stub-run.mjs"; _wf_brief_stub "$stub"
  _id_payload() {   # <runner file name> <issue JSON>
    case "$1" in
      tranche-runner.js) printf '{"repo":"/tmp/x","issues":[%s]}' "$2" ;;
      *)                 printf '{"repo":"/tmp/x","wave1":[%s]}' "$2" ;;
    esac
  }
  for r in tranche-runner.js wave-runner.js; do
    # <what the refusal must say>|<issue>
    while IFS='|' read -r what row; do
      [ -n "$row" ] || continue
      n=$(( n + 1 ))
      out="$(node "$stub" "$wf/$r" "$(_id_payload "$r" "$row")" 2>&1)"
      case "$out" in
        *'"ok":false'*"$what"*'"briefs":0'*) ;;
        *) cf "$r: an issue $row was not refused at 0 agents saying '$what': $(printf '%s' "$out" | cut -c1-240)" ;;
      esac
    done <<'ROWS'
no title, no branch|{"id":"ZZ-1"}
has no id|{"branch":"b","title":"t"}
is not an object|"ZZ-1"
no title|{"id":"ZZ-1","branch":"b","title":"  "}
no branch|{"id":"ZZ-1","title":"t"}
ROWS
    for payload in '{"id":"ZZ-1","branch":"b","title":"t"}' '{"id":"ZZ-1","title":"t","docsPath":true}'; do
      out="$(node "$stub" "$wf/$r" "$(_id_payload "$r" "$payload")" 2>&1)"
      case "$out" in *'"ok":true'*) ;; *) cf "(control) $r refused $payload, an issue it can brief: $(printf '%s' "$out" | cut -c1-240)" ;; esac
    done
    # ABLATION: the text test made always-true must let the id-only issue through.
    abl="$dir/abl-$r"
    sed 's/^const needsText = .*/const needsText = v => true/' "$wf/$r" > "$abl"
    if cmp -s "$abl" "$wf/$r"; then cf "(ablation) 'const needsText' is not in $r — re-anchor this case"
    else
      out="$(node "$stub" "$abl" "$(_id_payload "$r" '{"id":"ZZ-1"}')" 2>&1)"
      case "$out" in *'"ok":true'*) ;; *) cf "(ablation) with the required-text test removed $r still refused an id-only issue — the case cannot see the guard: $(printf '%s' "$out" | cut -c1-160)" ;; esac
    fi
  done
  rm -rf "$dir"
  unset -f _id_payload
  finish "both runners refuse an issue with no id, no title, no branch (off the docs path) or no object at all, by name and at 0 agents, and still run a full issue and a docs-path issue with no branch ($n refusal(s) driven, ablation-proven)"
}

# CASE — the wave runner refuses a wave that puts more than one leg in the main checkout, and a docs issue in a worktree.
#
# The legs of a wave run in parallel. The main checkout belongs to ONE of them (worktreeMode gives the others a
# worktree of their own), but three issues with no worktreeMode ran side by side in one checkout and the run
# reported ok. A docs-path issue has no branch, so worktreeMode on it briefed a worktree of a branch that does
# not exist. A wave of one, and a pair with one worktree leg, are the shapes that must still run.
case_wave_runner_refuses_a_wave_that_shares_one_checkout() {
  cf_reset
  local wf="$REAL_REPO_ROOT/.claude/workflows/wave-runner.js" stub out what w1 w2 n=0 abl dir
  [ -f "$wf" ] || _fixture_die "case_wave_runner_refuses_a_wave_that_shares_one_checkout: no wave-runner.js in the published kit at $REAL_REPO_ROOT"
  command -v node >/dev/null 2>&1 || { skp "the wave runner refuses a wave that shares one checkout" "node absent"; return; }
  dir="$(mktemp -d)"; _scratch_register "$dir"; stub="$dir/stub-run.mjs"; _wf_brief_stub "$stub"
  local AW='{"id":"ZZ-1","branch":"b1","title":"t","worktreeMode":"self"}'
  local A='{"id":"ZZ-1","branch":"b1","title":"t"}' B='{"id":"ZZ-2","branch":"b2","title":"t"}' C='{"id":"ZZ-3","branch":"b3","title":"t"}'
  local BW='{"id":"ZZ-2","branch":"b2","title":"t","worktreeMode":"self"}' CW='{"id":"ZZ-3","branch":"b3","title":"t","worktreeMode":"self"}'
  local DW='{"id":"ZZ-4","title":"t","docsPath":true,"worktreeMode":"self"}'
  local D5='{"id":"ZZ-5","title":"t","docsPath":true}' D6='{"id":"ZZ-6","title":"t","docsPath":true}'
  # <what the refusal must say>|<wave1 issues>|<wave2 issues>; an empty "what" is a CONTROL that must run
  while IFS='|' read -r what w1 w2; do
    [ -n "$w1" ] || continue
    n=$(( n + 1 ))
    out="$(node "$stub" "$wf" "{\"repo\":\"/tmp/x\",\"wave1\":[$w1],\"wave2\":[$w2]}" 2>&1)"
    if [ "$what" = "-" ]; then
      case "$out" in *'"ok":true'*) ;; *) cf "(control) a wave the runner can run was refused [$w1 / $w2]: $(printf '%s' "$out" | cut -c1-240)" ;; esac
    else
      case "$out" in
        *'"ok":false'*"$what"*'"briefs":0'*) ;;
        *) cf "wave [$w1 / $w2] was not refused at 0 agents saying '$what': $(printf '%s' "$out" | cut -c1-260)" ;;
      esac
    fi
  done <<ROWS
wave1 puts 3 issues in the main checkout (ZZ-1, ZZ-2, ZZ-3)|$A,$B,$C|
wave1 puts 2 issues in the main checkout (ZZ-1, ZZ-3)|$A,$BW,$C|
wave2 puts 2 issues in the main checkout (ZZ-2, ZZ-3)|$A|$B,$C
docsPath and worktreeMode|$A|$DW
wave1 puts 2 issues in the main checkout (ZZ-1, ZZ-2)|$A,$B|
wave1 puts 2 issues in the main checkout (ZZ-5, ZZ-6)|$D5,$D6|
-|$D5,$BW|
-|$A,$BW|$C
-|$A|
-|$AW,$BW|$CW
ROWS
  # Two docsPath issues: the remedy must say a docsPath issue cannot take worktreeMode, and name the way out.
  out="$(node "$stub" "$wf" "{\"repo\":\"/tmp/x\",\"wave1\":[$D5,$D6]}" 2>&1)"
  case "$out" in
    *'a docsPath issue cannot take worktreeMode'*'tranche-runner.js'*) ;;
    *) cf "two docsPath issues in one wave got a remedy that does not say a docsPath issue cannot take worktreeMode, or does not name tranche-runner.js: $(printf '%s' "$out" | cut -c1-300)" ;;
  esac
  # ABLATION (the docsPath half): the docsPath-and-worktreeMode test made never-true must let that issue run.
  abl="$dir/abl-docs-wave-runner.js"
  sed 's/if (it\.docsPath && it\.worktreeMode)/if (false \&\& it.docsPath \&\& it.worktreeMode)/' "$wf" > "$abl"
  if cmp -s "$abl" "$wf"; then cf "(ablation) 'if (it.docsPath && it.worktreeMode)' is not in wave-runner.js — re-anchor this case"
  else
    out="$(node "$stub" "$abl" "{\"repo\":\"/tmp/x\",\"wave1\":[$A],\"wave2\":[$DW]}" 2>&1)"
    case "$out" in *'"ok":true'*) ;; *) cf "(ablation) with the docsPath-and-worktreeMode test removed the runner still refused that issue — the case cannot see the guard: $(printf '%s' "$out" | cut -c1-160)" ;; esac
  fi
  # ABLATION: the count made unreachable must let three issues share the checkout.
  abl="$dir/abl-wave-runner.js"
  sed 's/inMain\.length > 1/inMain.length > 99/' "$wf" > "$abl"
  if cmp -s "$abl" "$wf"; then cf "(ablation) 'inMain.length > 1' is not in wave-runner.js — re-anchor this case"
  else
    out="$(node "$stub" "$abl" "{\"repo\":\"/tmp/x\",\"wave1\":[$A,$B,$C]}" 2>&1)"
    case "$out" in *'"ok":true'*) ;; *) cf "(ablation) with the main-checkout count removed the runner still refused three issues — the case cannot see the guard: $(printf '%s' "$out" | cut -c1-160)" ;; esac
  fi
  rm -rf "$dir"
  finish "the wave runner refuses, by name and at 0 agents, a wave with more than one issue in the main checkout (in either wave) and a docs-path issue in worktree mode, and still runs a wave of one, a pair with one worktree leg and a wave whose every leg has its own ($n wave(s) driven, ablation-proven)"
}

# CASE — a park fix round's brief says it answers a PARK, not an unmet AC.
#
# The park-QA leg that FAILs a park moves the issue back to in_progress and returns what makes the park
# unverifiable. The fix round reused the ordinary fix brief, which tells Dev to "address exactly these unmet AC": the
# findings are not AC, and nothing said the way out is a park that holds. The ordinary fix round (a QA FAIL of finished
# work) keeps its words.
case_a_park_fix_round_brief_says_it_answers_a_park() {
  cf_reset
  local wf="$REAL_REPO_ROOT/.claude/workflows/tranche-runner.js" dir stub out abl
  [ -f "$wf" ] || _fixture_die "case_a_park_fix_round_brief_says_it_answers_a_park: no tranche-runner.js in the published kit at $REAL_REPO_ROOT"
  command -v node >/dev/null 2>&1 || { skp "a park fix round's brief says it answers a park" "node absent"; return; }
  dir="$(mktemp -d)"; _scratch_register "$dir"; stub="$dir/drive.mjs"
  cat > "$stub" <<'STUBEOF'
import fs from 'node:fs'
const [file, argsJson, want] = process.argv.slice(2)
const src = fs.readFileSync(file, 'utf8').replace(/^export const meta/m, 'const meta')
const stubFor = (schema) => {
  const o = {}
  for (const [k, v] of Object.entries((schema && schema.properties) || {})) {
    if (!((schema.required || []).includes(k)) && /^OPTIONAL\./.test(v.description || '')) continue
    if (v.enum) o[k] = v.enum[0]
    else if (v.type === 'array') o[k] = k === 'observed' ? [{ claim: 'stub', command: 'stub', output: 'stub' }] : []
    else if (v.type === 'integer' || v.type === 'number') o[k] = 0
    else if (v.type === 'boolean') o[k] = true
    else if (v.type === 'object') o[k] = {}
    else o[k] = 'stub'
  }
  return o
}
// Dev parks (blocked) and the first park-QA FAILs with findings; every later reply is the stub default.
const seen = []
const parkable = !!JSON.parse(argsJson).issues[0].parkable
const agent = async (prompt, opts) => {
  opts = opts || {}
  const label = String(opts.label || '')
  seen.push([label, prompt])
  const r = opts.schema ? stubFor(opts.schema) : 'stub'
  if (parkable && (label.startsWith('dev:') || label.startsWith('dev-park-fix:'))) r.status = 'blocked'
  if (label.startsWith('park-qa:')) { r.verdict = 'FAIL_AC'; r.unmet = ['the write-up claims a repro it does not hold'] }
  if (label.startsWith('qa:')) { r.verdict = 'FAIL_AC'; r.unmet_ac = ['AC2 is unmet'] }
  return r
}
const parallel = async (t) => Promise.all(t.map((f) => f()))
const pipeline = async (items, ...stages) => Promise.all(items.map(async (it, i) => { let acc = it; for (const s of stages) acc = await s(acc, it, i); return acc }))
const body = new Function('agent', 'parallel', 'pipeline', 'phase', 'log', 'args', 'budget', 'return (async () => { ' + src + ' })()')
try {
  await body(agent, parallel, pipeline, () => {}, () => {}, JSON.parse(argsJson), { total: null, spent: () => 0, remaining: () => Infinity })
  for (const [l, p] of seen) if (l.startsWith(want)) console.log(p)
} catch (e) { console.log('THREW:' + String((e && e.message) || e)) }
STUBEOF
  local parked='{"repo":"/tmp/x","issues":[{"id":"ZZ-1","branch":"b","title":"t","parkable":true}]}'
  local plain='{"repo":"/tmp/x","issues":[{"id":"ZZ-1","branch":"b","title":"t"}]}'
  out="$(node "$stub" "$wf" "$parked" dev-park-fix: 2>&1)"
  [ -n "$out" ] || _fixture_die "case_a_park_fix_round_brief_says_it_answers_a_park: no dev-park-fix: brief was composed."
  printf '%s\n' "$out" | grep -F 'THIS IS A FIX ROUND ON A PARK' >/dev/null \
    || cf "the park fix round's brief does not say it answers a park (it should carry 'THIS IS A FIX ROUND ON A PARK'): $(printf '%s' "$out" | grep -F 'FIX ROUND' | cut -c1-200)"
  printf '%s\n' "$out" | grep -F 'unmet AC' >/dev/null \
    && cf "the park fix round's brief still tells Dev to address 'unmet AC', which are not what park-QA returned"
  printf '%s\n' "$out" | grep -F 'the write-up claims a repro it does not hold' >/dev/null \
    || cf "the park fix round's brief does not carry park-QA's findings"
  out="$(node "$stub" "$wf" "$plain" dev-fix: 2>&1)"
  printf '%s\n' "$out" | grep -F 'QA bounced the issue back to in_progress with these unmet AC' >/dev/null \
    || cf "(control) the ordinary fix round's brief lost its words about the unmet AC: $(printf '%s' "$out" | cut -c1-160)"
  printf '%s\n' "$out" | grep -F 'ON A PARK' >/dev/null && cf "(control) the ordinary fix round's brief says it answers a park"
  # ABLATION: the park flag dropped from the call must bring the old brief back.
  abl="$dir/abl.js"
  sed 's/devPrompt(issue, parkNotes, true)/devPrompt(issue, parkNotes)/' "$wf" > "$abl"
  if cmp -s "$abl" "$wf"; then cf "(ablation) 'devPrompt(issue, parkNotes, true)' is not in tranche-runner.js — re-anchor this case"
  else
    out="$(node "$stub" "$abl" "$parked" dev-park-fix: 2>&1)"
    printf '%s\n' "$out" | grep -F 'ON A PARK' >/dev/null && cf "(ablation) with the park flag dropped the brief still said it answers a park — the case cannot see the call"
  fi
  rm -rf "$dir"
  finish "tranche-runner's park fix round briefs Dev as answering a park-QA FAIL (its findings, a park that holds), not as an unmet-AC fix, while the ordinary fix round keeps its words; the call that sets it is ablation-proven"
}

# THE RUNNERS' BRIEFS, as one worker reads them: `_rb_args` builds a payload of one issue, `_rb_brief` composes the Dev brief
# (nothing is dispatched) and prints it raw.
_rb_args() {   # <runner file name> <extra per-issue keys: a leading comma, or empty>
  case "$1" in
    tranche-runner.js) printf '{"repo":"/tmp/x","issues":[{"id":"ZZ-1","branch":"b","title":"t"%s}]}' "$2" ;;
    *)                 printf '{"repo":"/tmp/x","wave1":[{"id":"ZZ-1","branch":"b","title":"t"%s}]}' "$2" ;;
  esac
}
_rb_brief() {   # <driver> <runner file> <extra keys> [<leg label prefix, default dev:>]
  node "$1" "$2" "$(_rb_args "$(basename "$2")" "$3")" "${4:-dev:}" 2>&1
}

# CASE — each runner's read line sends a worker to the PROJECT.md sections it reads, not the whole file.
#
# The headings are derived from the line itself and checked against the project's PROJECT.md, so a
# renamed heading reddens here instead of sending a worker to a section that is not there.
case_runner_read_line_reads_project_md_by_section() {
  cf_reset
  local wf="$REAL_REPO_ROOT/.claude/workflows" proj="$REAL_REPO_ROOT/PROJECT.md" dir stub r n=0 f abl
  [ -d "$wf" ] || _fixture_die "case_runner_read_line_reads_project_md_by_section: no .claude/workflows/ in the published kit at $REAL_REPO_ROOT"
  [ -f "$proj" ] || _fixture_die "case_runner_read_line_reads_project_md_by_section: no PROJECT.md at $REAL_REPO_ROOT"
  command -v node >/dev/null 2>&1 || { skp "each runner's read line names PROJECT.md sections" "node absent"; return; }
  dir="$(mktemp -d)"; _scratch_register "$dir"; stub="$dir/drive.mjs"; _runner_record_stub "$stub"
  _rl_findings() {   # <runner file> -> one finding per line
    local out line heads h
    out="$(_rb_brief "$stub" "$1" '')"
    line="$(printf '%s\n' "$out" | grep '^- Read AGENTS.md' | sed -n '1p')"
    [ -n "$line" ] || { echo "the Dev brief has no '- Read AGENTS.md' read line"; return; }
    heads="$(printf '%s\n' "$line" | grep -o '"#\{2,3\} [^"]*"' | sed 's/^"//; s/"$//')"
    [ -n "$heads" ] || { echo "the read line names no PROJECT.md section, so it sends the worker to the whole file. Next: name the sections the role reads in the runner's read line"; return; }
    printf '%s\n' "$heads" | grep -Fx -- '### The binding gate' >/dev/null \
      || echo "the read line does not name \"### The binding gate\", which QA reads"
    while IFS= read -r h; do
      awk -v h="$h" 'index($0, h) == 1 { c = substr($0, length(h) + 1, 1); if (c == "" || c == " ") f = 1 } END { exit !f }' "$proj" \
        || echo "the read line names '$h', and PROJECT.md has no such heading. Next: restore the heading, or edit the runner's read line (a hand merge at the next upgrade)"
    done <<EOF
$heads
EOF
  }
  for r in tranche-runner.js wave-runner.js; do
    n=$(( n + 1 ))
    f="$(_rl_findings "$wf/$r")"
    [ -z "$f" ] || cf "$r: $(printf '%s' "$f" | tr '\n' ' ')"
    # ABLATION, one per check: a heading renamed in a copy, and the line put back to the whole file.
    abl="$dir/$r"
    sed 's/"## Quality bar"/"## Quality barr"/' "$wf/$r" > "$abl"
    if cmp -s "$abl" "$wf/$r"; then cf "(ablation) the heading \"## Quality bar\" is not in $r's read line — re-anchor this case"
    else [ -n "$(_rl_findings "$abl")" ] || cf "(ablation) a heading renamed in $r's read line was not found — the heading check cannot bite"; fi
    sed 's/ (QA also "### The binding gate")//' "$wf/$r" > "$abl"
    if cmp -s "$abl" "$wf/$r"; then cf "(ablation) QA's binding-gate heading is not in $r's read line — re-anchor this case"
    else [ -n "$(_rl_findings "$abl")" ] || cf "(ablation) the binding gate dropped from $r's read line was not found — the QA check cannot bite"; fi
    sed 's/^- Read AGENTS.md first.*$/- Read AGENTS.md first, then PROJECT.md, then your role doc, then the issue file./' "$wf/$r" > "$abl"
    [ -n "$(_rl_findings "$abl")" ] || cf "(ablation) the whole-file read line passed for $r — the section check cannot bite"
  done
  rm -rf "$dir"
  unset -f _rl_findings
  finish "both runners' read line names PROJECT.md sections that exist, never the whole file, and each check is ablation-proven ($n runner(s), nothing dispatched)"
}

# CASE — each runner's read line starts where the leaf workers' own read order starts.
#
# A leg runs on the runner's brief and, when it is typed, on its agent file as well. The brief told a worker to read
# PROJECT.md first and AGENTS.md second; the agent file says AGENTS.md first and PROJECT.md by the sections the role doc
# names. Two orders for one worker leaves it to pick. The first file each names is derived from both sides.
case_runner_read_order_starts_where_the_leaf_workers_do() {
  cf_reset
  local wf="$REAL_REPO_ROOT/.claude/workflows" ad="" d dir stub r w line first want n=0 abl
  [ -d "$wf" ] || _fixture_die "case_runner_read_order_starts_where_the_leaf_workers_do: no .claude/workflows/ in the published kit at $REAL_REPO_ROOT"
  for d in "$REAL_REPO_ROOT/_claude/agents" "$REAL_REPO_ROOT/.claude/agents"; do [ -d "$d" ] && ad="$d"; done
  [ -n "$ad" ] || { skp "each runner's read line starts where the leaf workers' read order starts" "no agents/ directory"; return; }
  command -v node >/dev/null 2>&1 || { skp "each runner's read line starts where the leaf workers' read order starts" "node absent"; return; }
  dir="$(mktemp -d)"; _scratch_register "$dir"; stub="$dir/drive.mjs"; _runner_record_stub "$stub"
  _ro_first() {   # <runner file> -> the file the brief's read line names first
    _rb_brief "$stub" "$1" '' | grep '^- Read ' | sed -n '1s/^- Read \([A-Za-z.]*\) first.*/\1/p'
  }
  _ro_findings() {   # <runner file> -> one finding per line
    local got
    got="$(_ro_first "$1")"
    [ -n "$got" ] || { echo "the Dev brief has no '- Read <file> first' line"; return; }
    for w in dev-worker.md qa-worker.md; do
      [ -f "$ad/$w" ] || { echo "(instrument) $w is not in $ad"; continue; }
      want="$(awk '/^## Read order/ { f = 1; next } f && NF { print; exit }' "$ad/$w" | sed -n 's/^`\([A-Za-z.]*\)`.*/\1/p')"
      [ -n "$want" ] || { echo "$w's Read order section does not open on a file named in backticks"; continue; }
      [ "$got" = "$want" ] || echo "the brief reads $got first and $w reads $want first"
    done
  }
  for r in tranche-runner.js wave-runner.js; do
    n=$(( n + 1 ))
    line="$(_ro_findings "$wf/$r")"
    [ -z "$line" ] || cf "$r: $(printf '%s' "$line" | tr '\n' ' ')"
    abl="$dir/$r"
    sed 's/^- Read AGENTS.md first, then/- Read PROJECT.md first, then/' "$wf/$r" > "$abl"
    if cmp -s "$abl" "$wf/$r"; then cf "(ablation) the read line is not in $r — re-anchor this case"
    else [ -n "$(_ro_findings "$abl")" ] || cf "(ablation) a read line that starts at PROJECT.md was not found in $r — the comparison cannot bite"; fi
  done
  rm -rf "$dir"
  unset -f _ro_first _ro_findings
  finish "each runner's read line names the file the Dev and QA leaf workers' Read order names first, both sides derived from the files and the comparison ablation-proven ($n runner(s), nothing dispatched)"
}

# CASE — each runner's Dev brief carries the issue's rigor tier, and refuses a tier that is not one.
#
# The tier is the one signal that sends a Dev leg down the lite chain (TIER 1 skips brainstorming and
# writing-plans). A runner that cannot carry it leaves every leg on the full chain; one that takes any value
# would carry a typo as an instruction.
case_runner_brief_carries_the_issues_tier() {
  cf_reset
  local wf="$REAL_REPO_ROOT/.claude/workflows" dir stub stub2 r t out n=0 abl
  [ -d "$wf" ] || _fixture_die "case_runner_brief_carries_the_issues_tier: no .claude/workflows/ in the published kit at $REAL_REPO_ROOT"
  command -v node >/dev/null 2>&1 || { skp "each runner's Dev brief carries the issue's tier" "node absent"; return; }
  dir="$(mktemp -d)"; _scratch_register "$dir"; stub="$dir/drive.mjs"; stub2="$dir/brief.mjs"
  _runner_record_stub "$stub"; _wf_brief_stub "$stub2"
  for r in tranche-runner.js wave-runner.js; do
    n=$(( n + 1 ))
    for t in 1 2 3; do
      out="$(_rb_brief "$stub" "$wf/$r" ",\"tier\":$t")"
      printf '%s\n' "$out" | grep -F -- "- Tier: TIER $t" >/dev/null || cf "$r: a tier $t issue's Dev brief has no '- Tier: TIER $t' line"
    done
    out="$(_rb_brief "$stub" "$wf/$r" ',"tier":"2"')"
    printf '%s\n' "$out" | grep -F -- '- Tier: TIER 2' >/dev/null || cf "$r: a tier given as the string \"2\" is not carried as TIER 2"
    case "$r" in tranche-runner.js) grep -F 'tier?' "$wf/$r" >/dev/null || cf "$r: the // args: comment does not list tier?, so the parse refusal points at a shape that omits it" ;; esac
    out="$(_rb_brief "$stub" "$wf/$r" '')"
    printf '%s\n' "$out" | grep -F -- '- Tier: not set, so run the full skill chain' >/dev/null || cf "$r: an issue with no tier does not tell the Dev leg to run the full skill chain"
    out="$(node "$stub2" "$wf/$r" "$(_rb_args "$r" ',"tier":4')" 2>&1)"
    { printf '%s' "$out" | grep -F '"ok":false' >/dev/null && printf '%s' "$out" | grep -F '"briefs":0' >/dev/null && printf '%s' "$out" | grep -F 'tier' >/dev/null; } \
      || cf "$r did not refuse tier 4 by name at 0 agents: $(printf '%s' "$out" | cut -c1-200)"
    # A tier that is not a number or a string is refused as the signoff check refuses one, never read through String():
    # [2] would print as "2".
    for t in '[2]' 'true'; do
      out="$(node "$stub2" "$wf/$r" "$(_rb_args "$r" ",\"tier\":$t")" 2>&1)"
      { printf '%s' "$out" | grep -F '"ok":false' >/dev/null && printf '%s' "$out" | grep -F '"briefs":0' >/dev/null && printf '%s' "$out" | grep -F 'tier' >/dev/null; } \
        || cf "$r did not refuse tier $t by name at 0 agents: $(printf '%s' "$out" | cut -c1-200)"
    done
    # ABLATION, one per check: the shape guard removed, the value check removed, and the key dropped from the admitted set.
    abl="$dir/$r"
    sed "s/(typeof t === 'number' || typeof t === 'string') \&\& //" "$wf/$r" > "$abl"
    if cmp -s "$abl" "$wf/$r"; then cf "(ablation) the shape guard of tierOk is not in $r — re-anchor this case"
    else
      out="$(node "$stub2" "$abl" "$(_rb_args "$r" ',"tier":[2]')" 2>&1)"
      printf '%s' "$out" | grep -F '"ok":true' >/dev/null || cf "(ablation) with the shape guard removed, $r still refused tier [2] — the guard cannot bite"
    fi
    sed 's/!tierOk(it\.tier)/false/' "$wf/$r" > "$abl"
    if cmp -s "$abl" "$wf/$r"; then cf "(ablation) the value check '!tierOk(it.tier)' is not in $r — re-anchor this case"
    else
      out="$(node "$stub2" "$abl" "$(_rb_args "$r" ',"tier":4')" 2>&1)"
      printf '%s' "$out" | grep -F '"ok":true' >/dev/null || cf "(ablation) with the value check removed, $r still refused tier 4 — the refusal check cannot bite"
    fi
    sed "s/'tier', //" "$wf/$r" > "$abl"
    if cmp -s "$abl" "$wf/$r"; then cf "(ablation) 'tier' is not in $r's ISSUE_KEYS — re-anchor this case"
    else
      out="$(node "$stub2" "$abl" "$(_rb_args "$r" ',"tier":1')" 2>&1)"
      printf '%s' "$out" | grep -F '"ok":false' >/dev/null || cf "(ablation) with 'tier' out of ISSUE_KEYS, $r still took a tier — the admitted-key check cannot bite"
    fi
  done
  rm -rf "$dir"
  finish "both runners' Dev brief carries the issue's tier (or says none is set) and refuse a tier outside 1, 2 and 3, or one that is neither a number nor a string, by name at 0 agents, each check ablation-proven ($n runner(s), nothing dispatched)"
}

# CASE — each runner's Dev brief states one TDD rule, the same for a code issue and a docs one.
#
# A brief that says "no TDD cycle" for docs and "no exceptions" for code, beside a role doc that says
# "TDD loop inside every task", leaves a worker to pick one. The rule is keyed on whether the diff touches a
# test path, which the project declares in TEST_GLOBS.
case_runner_dev_brief_states_one_tdd_rule() {
  cf_reset
  local wf="$REAL_REPO_ROOT/.claude/workflows" dir stub r d out k n=0 abl rule='TDD for code; none for a docs-only diff'
  [ -d "$wf" ] || _fixture_die "case_runner_dev_brief_states_one_tdd_rule: no .claude/workflows/ in the published kit at $REAL_REPO_ROOT"
  command -v node >/dev/null 2>&1 || { skp "each runner's Dev brief states one TDD rule" "node absent"; return; }
  dir="$(mktemp -d)"; _scratch_register "$dir"; stub="$dir/drive.mjs"; _runner_record_stub "$stub"
  _td_findings() {   # <runner file> -> one finding per line
    local o k
    for k in '' ',"docsPath":true'; do
      o="$(_rb_brief "$stub" "$1" "$k")"
      [ "$(printf '%s\n' "$o" | grep -F -c -- "$rule")" = 1 ] || echo "the brief${k:+ of a docs issue} does not state '$rule' exactly once"
      printf '%s\n' "$o" | grep -F 'CODE_GLOBS or TEST_GLOBS' >/dev/null || echo "the brief${k:+ of a docs issue} does not key the rule on CODE_GLOBS or TEST_GLOBS"
      printf '%s\n' "$o" | grep -F -e 'no TDD cycle' -e 'no exceptions' >/dev/null && echo "the brief${k:+ of a docs issue} still holds a second TDD rule ('no TDD cycle' or 'no exceptions')"
    done
  }
  for r in tranche-runner.js wave-runner.js; do
    n=$(( n + 1 ))
    out="$(_td_findings "$wf/$r")"
    [ -z "$out" ] || cf "$r: $(printf '%s' "$out" | tr '\n' ' ')"
    abl="$dir/$r"
    sed 's/TDD for code; none for a docs-only diff/TDD for code, docs excepted/' "$wf/$r" > "$abl"
    if cmp -s "$abl" "$wf/$r"; then cf "(ablation) '$rule' is not in $r — re-anchor this case"
    else [ -n "$(_td_findings "$abl")" ] || cf "(ablation) the rule reworded in a copy of $r was not found — the rule check cannot bite"; fi
    sed 's/TEST_GLOBS/the test globs/' "$wf/$r" > "$abl"
    [ -n "$(_td_findings "$abl")" ] || cf "(ablation) TEST_GLOBS taken out of a copy of $r was not found — the key check cannot bite"
    sed 's/CODE_GLOBS or //' "$wf/$r" > "$abl"
    [ -n "$(_td_findings "$abl")" ] || cf "(ablation) CODE_GLOBS taken out of a copy of $r was not found — the code key check cannot bite"
    sed 's/failing test first/failing test first, no exceptions/' "$wf/$r" > "$abl"
    [ -n "$(_td_findings "$abl")" ] || cf "(ablation) a second TDD rule added to a copy of $r was not found — the second-rule check cannot bite"
  done
  rm -rf "$dir"
  unset -f _td_findings
  finish "both runners' Dev brief states '$rule' once, keyed on CODE_GLOBS or TEST_GLOBS, for a code issue and a docs one, with no second TDD rule, each check ablation-proven ($n runner(s), nothing dispatched)"
}

# CASE — each runner leg's brief gives one way to get its branch.
#
# A Dev leg on a code path works in its own working copy: its brief creates the branch there once and ends by
# detaching, which frees the branch for QA. A QA leg either switches to the branch or, in the wave runner's
# worktree mode, adds a worktree of its own. A brief that gives a leg two ways leaves it to pick one, and one of
# them may be in a checkout the leg must never touch. The commands are RUN as the briefs print them: the Dev's
# two, then the QA's, which git refuses while the Dev's copy still holds the branch. The Dev's new branch tracks
# nothing: one that tracks the trunk makes a bare `git push` fail with a hint to push the branch onto the trunk.
# The pair a seated Dev types is in the Dev role doc and is run from there: its new branch tracks nothing too,
# and the command for a branch that exists checks it out.
case_wave_brief_has_one_branch_procedure_per_leg() {
  cf_reset
  local wf="$REAL_REPO_ROOT/.claude/workflows" devdoc="$REAL_REPO_ROOT/.claude/roles/dev.md" dir stub abl out r row what n=0
  [ -f "$wf/wave-runner.js" ] && [ -f "$wf/tranche-runner.js" ] || _fixture_die "case_wave_brief_has_one_branch_procedure_per_leg: a runner is missing from the published kit at $REAL_REPO_ROOT"
  command -v node >/dev/null 2>&1 || { skp "each runner leg's brief gives one way to get its branch" "node absent"; return; }
  dir="$(mktemp -d)"; _scratch_register "$dir"; stub="$dir/drive.mjs"; _runner_record_stub "$stub"
  _bp_count() { printf '%s\n' "$1" | grep -oE -- "$2" | wc -l; }   # <text> <pattern>
  _bp_findings() {   # <runner file> -> one finding per line
    local o k x second='create (a |the )?branch|git checkout -b|git switch (-C|--create)|git branch b' make='git switch (--[a-z-]+ )*-c '
    for k in '' ',"worktreeMode":"self"'; do
      [ -z "$k" ] || [ "$(basename "$1")" = wave-runner.js ] || continue   # only the wave runner takes the key
      o="$(_rb_brief "$stub" "$1" "$k")"; x="the Dev brief${k:+ of a worktreeMode issue}"
      [ "$(_bp_count "$o" "$make")" -eq 1 ] || echo "$x does not say 'git switch ... -c' exactly once"
      printf '%s\n' "$o" | grep -E "${make}b [^;]*;.*git switch --detach" >/dev/null || echo "$x does not create its branch and end with 'git switch --detach'"
      printf '%s\n' "$o" | grep -E "$second|git worktree add" >/dev/null && echo "$x gives a second way to get its branch"
      o="$(_rb_brief "$stub" "$1" "$k" qa:)"; x="the QA brief${k:+ of a worktreeMode issue}"
      printf '%s\n' "$o" | grep -E "$second|$make" >/dev/null && echo "$x tells QA to create a branch"
      if [ -n "$k" ]; then
        [ "$(_bp_count "$o" 'git worktree add')" -eq 1 ] || echo "$x does not say 'git worktree add' exactly once"
        [ "$(_bp_count "$o" 'git fetch, then git switch')" -eq 0 ] || echo "$x also tells it to switch to the branch, a second way"
      else
        [ "$(_bp_count "$o" 'git fetch, then git switch')" -eq 1 ] || echo "$x does not say 'git fetch, then git switch' exactly once"
        [ "$(_bp_count "$o" 'git worktree add')" -eq 0 ] || echo "$x also carries a worktree procedure, a second way"
      fi
    done
  }
  for r in tranche-runner.js wave-runner.js; do
    n=$(( n + 1 ))
    out="$(_bp_findings "$wf/$r")"
    [ -z "$out" ] || cf "$r: $(printf '%s' "$out" | tr '\n' ' ')"
    abl="$dir/$r"
    # Each ablation plants into a copy at a token the brief cannot lose without changing what it says.
    while IFS='|' read -r what row; do
      sed "$row" "$wf/$r" > "$abl"
      if cmp -s "$abl" "$wf/$r"; then cf "(ablation) $r: nothing to plant '$what' at — re-anchor this case"
      else [ -n "$(_bp_findings "$abl")" ] || cf "(ablation) $r: $what was not found — the check cannot bite"; fi
    done <<'ROWS'
a 'create branch' line beside the Dev's command|s/CODE PATH: /CODE PATH: create branch ${issue.branch} from a fresh trunk. /
a second git switch -c|s/CODE PATH: /CODE PATH: git switch -c ${issue.branch}-again; /
a worktree for the Dev|s/CODE PATH: /CODE PATH: git worktree add ..\/elsewhere ${issue.branch}. /
a Dev brief that never detaches|s/git switch --detach/git status/g
a worktree beside QA's switch|s/git fetch, then git switch/git fetch, then git worktree add elsewhere, or git switch/
ROWS
  done
  r=wave-runner.js; abl="$dir/$r"
  awk '{ print } /git worktree add .*<the-branch-under-review>/ { print }' "$wf/$r" > "$abl"
  if cmp -s "$abl" "$wf/$r"; then cf "(ablation) the worktree mode's command is not in $r — re-anchor this case"
  else _bp_findings "$abl" | grep -F "exactly once" >/dev/null || cf "(ablation) the worktree command given twice was not found — the count cannot bite"; fi
  _bp_repo() {   # <dir> <trunk> -> a bare remote and a clone of it, in <dir>/c
    mkdir -p "$1" && git init -q --bare "$1/o.git" && git -C "$1/o.git" symbolic-ref HEAD "refs/heads/$2" \
      && git clone --no-local -q "$1/o.git" "$1/c" 2>/dev/null \
      && git -C "$1/c" -c user.name=t -c user.email=t@example.invalid commit -q --allow-empty -m "[Dev] base" \
      && git -C "$1/c" push -q origin "HEAD:refs/heads/$2" 2>/dev/null && git -C "$1/c" fetch -q origin
  }
  _bp_run() {   # <runner file> <scratch name> <detach|keep> -> findings from running the Dev's commands, then QA's
    local o make leave review trunk up where k='' at="$dir/$2"
    [ "$(basename "$1")" != wave-runner.js ] || k=',"worktreeMode":"self"'
    o="$(_rb_brief "$stub" "$1" "$k")"
    make="$(printf '%s\n' "$o" | grep -oE 'git switch (--[a-z-]+ )*-c b [^;]+' | head -1)"
    leave="$(printf '%s\n' "$o" | grep -oF 'git switch --detach' | head -1)"
    o="$(_rb_brief "$stub" "$1" "$k" qa:)"
    if [ -n "$k" ]; then review="$(printf '%s\n' "$o" | grep -oE 'git worktree add [^ ]+ <the-branch-under-review>' | head -1)"; where="$at/qa"
    else review="$(printf '%s\n' "$o" | grep -oF 'git switch b' | head -1)"; where="$at/c"; fi
    [ -n "$make" ] && [ -n "$leave" ] && [ -n "$review" ] || { echo "the briefs do not hold the three commands to run"; return 0; }
    trunk="${make##*/}"
    review="${review//<the-branch-under-review>/b}"; review="${review//\/tmp\/wt-qa-<issue-id>/$where}"
    _bp_repo "$at" "$trunk" && git -C "$at/c" worktree add -q --detach "$at/dev" "origin/$trunk" >/dev/null 2>&1 \
      || { echo "(instrument) the scratch repository could not be built"; return 0; }
    ( cd "$at/dev" && sh -c "$make" ) >/dev/null 2>&1 || { echo "the Dev's command fails in its own working copy: $make"; return 0; }
    up="$(git -C "$at/dev" rev-parse --abbrev-ref '@{u}' 2>/dev/null)" && echo "the Dev's command leaves the new branch tracking $up: $make"
    if [ "$3" = detach ]; then ( cd "$at/dev" && sh -c "$leave" ) >/dev/null 2>&1 || echo "the Dev's closing command fails: $leave"; fi
    ( cd "$at/c" && sh -c "$review" ) >/dev/null 2>&1 && [ "$(git -C "$where" branch --show-current 2>/dev/null)" = b ] \
      || echo "QA's command does not get the branch: $review"
  }
  for r in tranche-runner.js wave-runner.js; do
    abl="$dir/$r"
    row="$(_bp_run "$wf/$r" "run-$r" detach)"
    [ -z "$row" ] || cf "$r: $(printf '%s' "$row" | tr '\n' ' ')"
    _bp_run "$wf/$r" "kept-$r" keep | grep -F "QA's command does not get the branch" >/dev/null \
      || cf "(ablation) $r: QA got the branch while the Dev's copy still held it — the run cannot tell whether the Dev detached"
    sed 's/git switch --no-track -c/git switch -c/' "$wf/$r" > "$abl"
    if cmp -s "$abl" "$wf/$r"; then cf "(ablation) $r: no 'git switch --no-track -c' to take the option from — re-anchor this case"
    else _bp_run "$abl" "tracks-$r" detach | grep -F 'tracking' >/dev/null || cf "(ablation) $r: a Dev command that tracks the trunk passed — the check cannot bite"; fi
  done
  _bp_seated() {   # <dev role doc> <scratch name> -> findings from running a seated Dev's two commands
    local new have at br="feature/ZZ-1-x" r="$dir/$2"
    new="$(grep -oE 'git worktree add [^`]*-b <branch>[^`]*' "$1" | head -1)"
    have="$(grep -oE 'an existing branch: `git worktree add [^`]+' "$1" | head -1 | sed 's/^[^`]*`//')"
    [ -n "$new" ] && [ -n "$have" ] || { echo "dev.md does not give both commands (a new branch, and 'an existing branch:')"; return 0; }
    new="${new//<branch>/$br}"; new="${new//<remote>/origin}"; new="${new//<trunk>/main}"; have="${have//<branch>/$br}"
    at="$r/c/.worktrees/$br"
    _bp_repo "$r" main || { echo "(instrument) the scratch repository could not be built"; return 0; }
    ( cd "$r/c" && sh -c "$new" ) >/dev/null 2>&1 || { echo "the creating command fails on a first pickup: $new"; return 0; }
    [ "$(git -C "$at" branch --show-current 2>/dev/null)" = "$br" ] || echo "the creating command did not leave the worktree on the issue's branch"
    git -C "$at" rev-parse --abbrev-ref '@{u}' >/dev/null 2>&1 && echo "the creating command leaves the new branch tracking $(git -C "$at" rev-parse --abbrev-ref '@{u}'), so a bare push is refused"
    git -C "$r/c" worktree remove --force "$at" >/dev/null 2>&1
    ( cd "$r/c" && sh -c "$have" ) >/dev/null 2>&1 && [ "$(git -C "$at" branch --show-current 2>/dev/null)" = "$br" ] \
      || echo "the command for a branch that exists does not check it out: $have"
  }
  row="$(_bp_seated "$devdoc" seated)"
  [ -z "$row" ] || cf "$(printf '%s' "$row" | tr '\n' ' ')"
  abl="$dir/dev.md"
  sed 's/git worktree add --no-track -b/git worktree add -b/' "$devdoc" > "$abl"
  if cmp -s "$abl" "$devdoc"; then cf "(ablation) the seated creating command is not in dev.md — re-anchor this case"
  else _bp_seated "$abl" seatedabl | grep -F 'tracking' >/dev/null || cf "(ablation) a creating command that tracks the trunk passed — the check cannot bite"; fi
  rm -rf "$dir"
  unset -f _bp_count _bp_findings _bp_repo _bp_run _bp_seated
  finish "each runner leg's brief gives one way to its branch: the Dev creates it with 'git switch -c' once and ends detached, QA switches to it or, in worktree mode, adds its own worktree; run as printed, the Dev's new branch tracks nothing and QA gets it only after the Dev detaches; dev.md's seated pair creates a branch that tracks nothing and checks out one that exists; each check is ablation-proven ($n runner(s), nothing dispatched)"
}

# CASE — settings.json.example never glosses a placeholder it does not contain.
#
# Bidirectional: every glossed <token> appears in the file (a gloss must not outlive its
# subject), and every <token> in the file is glossed (a fix must not delete a gloss while the
# token stays).
case_settings_example_glosses_only_real_placeholders() {
  cf_reset
  # $REAL_REPO_ROOT, not a sandbox: this file is a kit deliverable for the operator to copy,
  # and an initialized project is not given it.
  local f="$REAL_REPO_ROOT/.claude/settings.json.example" declared present tok
  [ -f "$f" ] || _fixture_die "case_settings_example_glosses_only_real_placeholders: no .claude/settings.json.example in the published kit at $REAL_REPO_ROOT"

  python3 -c 'import json,sys; json.load(open(sys.argv[1]))' "$f" \
    || cf "settings.json.example is not valid JSON"

  # Tokens the file GLOSSES (keys of _PLACEHOLDERS, if that key exists at all) ...
  declared="$(python3 -c '
import json,sys
d=json.load(open(sys.argv[1]))
print("\n".join(k for k in d.get("_PLACEHOLDERS",{}) if k.startswith("<")))' "$f")"

  # ... versus tokens the file actually CONTAINS, everywhere but that map.
  present="$(python3 -c '
import json,re,sys
d=json.load(open(sys.argv[1]))
# Underscore keys are this file COMMENTING ON ITSELF - the carve-out that exists
# because JSON has no comment syntax. A token QUOTED in that commentary (including
# the note recording which tokens were REMOVED) is not a token to replace, and
# counting it is the self-scanning census defect: the explanation of an absence
# reads as a presence.
body=json.dumps({k:v for k,v in d.items() if not k.startswith("_")})
print("\n".join(sorted(set(re.findall(r"<[A-Za-z][A-Za-z-]*>", body)))))' "$f")"

  while IFS= read -r tok; do
    [ -n "$tok" ] || continue
    printf '%s\n' "$present" | grep -xF "$tok" >/dev/null \
      || cf "_PLACEHOLDERS glosses $tok, which appears NOWHERE else in the file — the adopter is told to replace text that is not there"
  done <<EOF
$declared
EOF

  while IFS= read -r tok; do
    [ -n "$tok" ] || continue
    printf '%s\n' "$declared" | grep -xF "$tok" >/dev/null \
      || cf "$tok appears in the file but no _PLACEHOLDERS entry says what to put there"
  done <<EOF
$present
EOF

  finish "settings.json.example: every <token> it glosses appears in it, and every <token> in it is glossed (both directions)"
}

# =============================================================================
# CASE — EVERY LEAF-WORKER DEFINITION CARRIES THE SECTIONS ITS SIBLINGS CARRY.
#
# The sections hold the quota discipline, the output budget and the commit rules. THE
# REQUIRED SET IS DERIVED BY MAJORITY, NEVER LISTED: a literal list goes blind when a section
# is added or renamed, and some definitions legitimately carry a section of their own, so set
# equality would redden on correct content.
# =============================================================================
case_leaf_workers_carry_the_common_sections() {
  cf_reset
  make_sandbox
  local ad="" d
  for d in "$REAL_REPO_ROOT/_claude/agents" "$REAL_REPO_ROOT/.claude/agents"; do [ -d "$d" ] && ad="$d"; done
  if [ -z "$ad" ]; then skp "leaf-worker definitions carry the sections their siblings carry" "no agents/ directory"; teardown; return; fi

  local n f base req missing=""
  n="$(ls "$ad"/*.md 2>/dev/null | wc -l | tr -d ' ')"
  [ "${n:-0}" -ge 5 ] \
    || _fixture_die "case_leaf_workers_carry_the_common_sections: only ${n:-0} definition(s) scanned — a majority over a lost operand finds nothing and passes."

  # Headings, normalised: the parenthetical differs legitimately per hat
  # ("Read order (before judging anything)" vs "(before probing anything)").
  req="$( for f in "$ad"/*.md; do
            [ -e "$f" ] || continue
            sed -n 's/^## //p' "$f" | sed 's/[[:space:]]*(.*)$//'
          done | sort | uniq -c | awk -v t="$n" '$1 * 2 > t { $1=""; sub(/^ /,""); print }' )"
  [ -n "$req" ] \
    || _fixture_die "case_leaf_workers_carry_the_common_sections: the derived required set is EMPTY — a zero-heading majority finds zero misses and reports PASS."

  while IFS= read -r f; do
    [ -n "$f" ] || continue
    base="$(basename "$f")"
    while IFS= read -r h; do
      [ -n "$h" ] || continue
      sed -n 's/^## //p' "$f" | sed 's/[[:space:]]*(.*)$//' | grep -xF "$h" >/dev/null \
        || missing="$missing
    $base is missing '$h'"
    done <<REQ_EOF
$req
REQ_EOF
  done <<DEFS_EOF
$(ls "$ad"/*.md)
DEFS_EOF

  [ -z "$missing" ] \
    || cf "a leaf-worker definition is missing a section every one of its siblings carries — that is where the quota discipline, the output budget and the commit rules live, so this worker is dispatched without the constraints the others run under:$missing"

  finish "every leaf-worker definition carries the sections a majority of them carry ($n definitions, $(printf '%s' "$req" | grep -c .) derived sections; a hat's own unique section is correctly NOT required)"
  teardown
}

# =============================================================================
# CASE — WHEREVER THE PROVISIONING CEILING IS STATED, THE SEAT RULE IS STATED WITH IT.
#
# The seat rule — the seat is human-partnered rather than a provisionable worker — must sit
# beside every statement of the provisioning ceiling. At some sites the retired model-class
# ban was the only sentence carrying it, so removing the ban can silently remove the rule.
#
# SCOPED TO roles/ AND agents/: a recursive sweep would match the harness itself.
# =============================================================================
case_provisioning_ceiling_keeps_the_seat_rule() {
  cf_reset
  make_sandbox
  local cd_="" d
  for d in "$REAL_REPO_ROOT/_claude" "$REAL_REPO_ROOT/.claude"; do [ -d "$d" ] && cd_="$d"; done
  if [ -z "$cd_" ]; then skp "the ceiling rule keeps the seat rule beside it" "no _claude/.claude directory"; teardown; return; fi

  local sites f n=0 missing=""
  sites="$( { grep -rl 'sanctioned ceiling' "$cd_/roles" "$cd_/agents" 2>/dev/null || true; } )"
  n="$(printf '%s\n' "$sites" | grep -c . || true)"
  [ "${n:-0}" -ge 5 ] \
    || _fixture_die "case_provisioning_ceiling_keeps_the_seat_rule: only ${n:-0} site(s) state the ceiling — the sweep lost its subject, which is not the same as a clean tree."

  while IFS= read -r f; do
    [ -n "$f" ] || continue
    # THE SEAT RULE, matched on its declared tokens rather than a whole sentence — the
    # wording differs legitimately between a role doc and a worker definition.
    grep -q 'human-partnered' "$f" && grep -q 'provisionable' "$f" \
      || missing="$missing $(basename "$f")"
  done <<SITES_EOF
$sites
SITES_EOF

  [ -z "$missing" ] \
    || cf "these state the provisioning ceiling but no longer state that the seat is human-partnered rather than a provisionable worker —$missing"

  finish "every site stating the provisioning ceiling ($n of them) also states the seat rule"
  teardown
}

# =============================================================================
# _model_ladder_row <ladder file> <label> — echo the row's Model-column value (the
# first backticked token after the label), or nothing if the row is absent or still unfilled
# ("<fill in" prefix, so "<fill in — the cheaper model>" also reads as unfilled). LABEL is
# matched as a bold-span PREFIX, never the whole span: some rows carry a trailing qualifier
# inside the same "**...**" ("XS / mechanical (any role)", "Spike / probe (`spike-worker`)").
# =============================================================================
_model_ladder_row() {
  local doc="$1" label="$2" line val
  line="$(grep -E "^\| \*\*${label}" "$doc" | head -1)"
  [ -n "$line" ] || return 0
  val="$(printf '%s\n' "$line" | sed -n 's/^[^|]*|[^|]*|[[:space:]]*`\([^`]*\)`.*/\1/p')"
  case "$val" in '<fill in'*|'') return 0 ;; esac
  printf '%s' "$val"
}

# =============================================================================
# _model_pins_vs_ladder <agents-dir> <ladder file: process/MODELS.md> — THE ADOPTED-TREE CHECK, factored
# to take a tree root so it can be driven against a SANDBOX FIXTURE (case_model_pins_vs_own_ladder
# below) as well as against REAL_REPO_ROOT (case_agent_model_pins_match_their_declaration's own
# branch).
#
# PRINTS, NEVER CALLS cf() ITSELF: every caller captures this function's output via
# `$(_model_pins_vs_ladder ...)`, and command substitution runs in a SUBSHELL — a cf() call
# inside it would mutate a copy of $_cf that vanishes when the subshell exits, so the finding
# would be silently lost, and a genuine mismatch in arm (c) below would read green. So this prints one
# "MISMATCH <message>" line per problem found and "SUMMARK <checked> <na>" last; the caller reads
# the last line for the counts and cf()s every MISMATCH line itself, in its own (non-subshell)
# context.
#
# class-key : ladder label : pin file — the same mapping scripts/set-models.sh uses, kept
# independent (a shared helper would let one silently drift and still read as agreement).
# =============================================================================
_model_pins_vs_ladder() {
  local ad="$1" orch="$2"
  local map='
refactorer:Refactorer:refactorer-worker.md
pm-mint:PM-hat mint:pm-mint.md
spike:Spike / probe:spike-worker.md
dev:Dev:dev-worker.md
qa:QA:qa-worker.md
cleanup:Cleanup / classifier:cleanup-worker.md
'
  local key label pin got checked=0 na=0 row_val
  while IFS=: read -r key label pin; do
    [ -n "$key" ] || continue
    row_val="$(_model_ladder_row "$orch" "$label")"
    if [ -z "$row_val" ]; then na=$((na + 1)); continue; fi
    [ -f "$ad/$pin" ] || { echo "MISMATCH the ladder's '$label' row is filled ($row_val) but $ad/$pin does not exist"; continue; }
    got="$(sed -n 's/^model:[[:space:]]*//p' "$ad/$pin" | head -1)"
    checked=$((checked + 1))
    [ "$got" = "$row_val" ] \
      || echo "MISMATCH '$label': the ladder says $row_val but $pin is pinned to ${got:-<no model: line>}"
  done <<MAP_EOF
$map
MAP_EOF
  echo "SUMMARY $checked $na"
}

# _run_model_pins_vs_ladder <agents-dir> <ladder file> — the caller-side half. Called as
# a PLAIN STATEMENT, never wrapped in `$(...)` (that would reintroduce the exact subshell bug this
# split exists to avoid): captures _model_pins_vs_ladder's own output (that inner capture is fine
# to subshell — nothing in IT calls cf), then cf()s every MISMATCH line and sets the globals
# MPL_CHECKED / MPL_NA — in THIS shell, the caller's — for the caller to read immediately after.
# =============================================================================
MPL_CHECKED=0; MPL_NA=0
_run_model_pins_vs_ladder() {
  local ad="$1" orch="$2" out line
  out="$(_model_pins_vs_ladder "$ad" "$orch")"
  MPL_CHECKED=0; MPL_NA=0
  while IFS= read -r line; do
    case "$line" in
      MISMATCH\ *) cf "${line#MISMATCH }" ;;
      SUMMARY\ *)  set -- $line; MPL_CHECKED="$2"; MPL_NA="$3" ;;
    esac
  done <<OUT_EOF
$out
OUT_EOF
}

# =============================================================================
# CASE — THE AGENT MODEL PINS MATCH WHAT THIS TREE DECLARES ABOUT THEM.
#
# TWO DIFFERENT TREES, TWO DIFFERENT ASSERTIONS (doctrine/model-provisioning.md § B.1/B.2):
# on the SHIPPED tree, the kit's own pattern — every worker says `model: inherit`, the session's own model, because a
# vendor's model name is a product fact and none ships (EXTRACTION.md § 4.10), and each still names an effort, which is no
# vendor's. On an ADOPTED tree that is the KIT's starting position, not the project's; the project's own ladder
# (process/MODELS.md, under orchestrator.md § Model & effort contract) is the authority instead, and a class whose row
# is still unfilled has nothing to check — N/A, never a silent pass on a widened rule
# (_tree_has_lived, shared with case_ship_state so the two cannot disagree about one tree).
# `inherit` is compared by equality, not against a list of vendors' names: a list passes the first name it lacks.
#
# THIS CASE READS REAL_REPO_ROOT — it can only ever exercise whichever branch matches the tree
# the suite runs from (the shipped branch, on every ordinary run). The adopted branch's own
# behaviour is exercised by case_model_pins_vs_own_ladder below, against a SANDBOX fixture, via
# the same _model_pins_vs_ladder this branch calls.
# =============================================================================
case_agent_model_pins_match_their_declaration() {
  cf_reset
  make_sandbox
  local ad="" d
  for d in "$REAL_REPO_ROOT/_claude/agents" "$REAL_REPO_ROOT/.claude/agents"; do
    [ -d "$d" ] && ad="$d"
  done
  if [ -z "$ad" ]; then skp "agent model pins match their declaration" "no agents/ directory"; teardown; return; fi
  # THE KIT'S OWN FILES ONLY. An agent file process/KIT-MANIFEST does not list is the project's (one it added, or one the
  # kit no longer ships and it kept, as an upgrade offers), and its pin is the project's choice: neither branch judges it.
  local man="$REAL_REPO_ROOT/process/KIT-MANIFEST" shipped="$SB_TMP/shipped-agents" af
  [ -f "$man" ] || _fixture_die "case_agent_model_pins_match_their_declaration: process/KIT-MANIFEST is absent, which the startup guard should already have refused."
  mkdir -p "$shipped" || _fixture_die "case_agent_model_pins_match_their_declaration: no scratch directory"
  for af in "$ad"/*.md; do
    [ -e "$af" ] || continue
    if awk -v p="${af#"$REAL_REPO_ROOT"/}" '!/^#/ && $2 == p { f = 1 } END { exit !f }' "$man"; then
      cp "$af" "$shipped/" || _fixture_die "case_agent_model_pins_match_their_declaration: could not copy ${af##*/}"
    fi
  done
  ad="$shipped"

  # The ladder is the project's own file, process/MODELS.md; the role doc holds only the contract.
  local lad=""
  [ -f "$REAL_REPO_ROOT/process/MODELS.md" ] && lad="$REAL_REPO_ROOT/process/MODELS.md"

  local lived_why; lived_why="$(_tree_has_lived)"

  if [ -n "$lived_why" ]; then
    # ── ADOPTED TREE: consistency against THIS PROJECT'S ladder, class by class. ──────────
    [ -n "$lad" ] || { skp_lived "agent model pins match their declaration" "$lived_why"; teardown; return; }

    _run_model_pins_vs_ladder "$ad" "$lad"
    local checked="$MPL_CHECKED" na="$MPL_NA"

    if [ "$checked" -eq 0 ] && [ "$na" -gt 0 ] && [ -z "$_cf" ]; then
      skp_lived "agent model pins match their declaration" "process/MODELS.md's ladder rows are still '<fill in>' — model-provisioning.md § B.2 is unratified, so there is nothing yet to check the pins against"
      teardown
      return
    fi
    finish "agent model pins match the project's own ladder: $checked class(es) checked, $na unfilled (N/A)"
    teardown
    return
  fi

  # ── SHIPPED TREE: no worker definition names a vendor's model. ──────────────────────────
  local f n=0 val eff
  for f in "$ad"/*.md; do
    [ -e "$f" ] || continue
    n=$((n + 1))
    val="$(sed -n 's/^model:[[:space:]]*//p' "$f" | head -1)"; eff="$(sed -n 's/^effort:[[:space:]]*//p' "$f" | head -1)"
    [ "$val" = inherit ] || cf "${f##*/} ships 'model: ${val:-<none>}', want 'model: inherit' (a vendor's model name is the project's to choose, and it goes stale on the vendor's schedule)"
    case "$eff" in ''|inherit) cf "${f##*/} ships no effort of its own ('${eff:-<none>}')" ;; esac
  done
  [ "$n" -ge 2 ] \
    || _fixture_die "case_agent_model_pins_match_their_declaration: only $n shipped definition(s) — the comparison above is vacuous."

  finish "every shipped leaf-worker definition ($n) says 'model: inherit', the session's own model, and names an effort; no vendor's model name ships in one"
  teardown
}

# =============================================================================
# CASE — THE DOCTRINE'S TIER TABLE GIVES EVERY LADDER CLASS ONE TIER, AND QA NONE BELOW DEV'S.
# The classes are lib/model-pins.sh's, by the label the ladder row carries; the tiers are the rows of
# process/doctrine/model-provisioning.md § B.2, strongest first. A class no row names leaves whoever fills
# process/MODELS.md with nothing to choose by, and one two rows name leaves two answers.
#   (ablation) on a copy with QA moved to the last row, the order is reported; with a class dropped, so is that.
# =============================================================================
_tier_problems() {  # <doctrine file> — one line per class with no tier or more than one, and one when QA's tier is below Dev's
  local c label
  { . "$REAL_SCRIPTS/lib/model-pins.sh"
    for c in $KIT_MODEL_CLASSES; do printf '%s\n' "$(kit_model_class_label "$c")"; done; } | awk -v doc="$1" '
    BEGIN {
      while ((getline l < doc) > 0) {
        if (l ~ /^## /) on = (l ~ /^## B\.2 /)
        if (!on || l !~ /^\| \*\*(Advanced|Normal|Light)\*\* \|/) continue
        rows++; split(l, f, "|"); k = split(f[4], w, ",")
        for (i = 1; i <= k; i++) { gsub(/^[ \t]+|[ \t]+$/, "", w[i]); n[w[i]]++; tier[w[i]] = rows }
      }
      if (rows != 3) print "the table holds " rows + 0 " tier row(s), want 3"
    }
    n[$0] != 1 { print $0 " is in " n[$0] + 0 " tier row(s), want 1" }
    END { if (tier["QA"] > tier["Dev"]) print "QA is given a lower tier than Dev" }'
}
case_the_tier_table_gives_every_ladder_class_one_tier() {
  cf_reset
  local L="model-provisioning.md § B.2's tier table names every work class of the ladder in exactly one tier, and gives QA no lower tier than Dev"
  local doc="$REAL_REPO_ROOT/process/doctrine/model-provisioning.md" out
  [ -f "$doc" ] && [ -f "$REAL_SCRIPTS/lib/model-pins.sh" ] || { skp "$L" "process/doctrine/model-provisioning.md or scripts/lib/model-pins.sh is absent"; return; }
  SB_TMP="$(mktemp -d)"; _scratch_register "$SB_TMP"
  out="$(_tier_problems "$doc")"
  [ -z "$out" ] || cf "$(printf '%s' "$out" | tr '\n' ';')"
  if [ -z "$out" ]; then
    awk '/^\| \*\*Normal\*\* \|/ { sub(/, QA/, "") } /^\| \*\*Light\*\* \|/ { sub(/ \|[ \t]*$/, ", QA |") } { print }' "$doc" > "$SB_TMP/low.md"
    [ "$(_tier_problems "$SB_TMP/low.md")" = "QA is given a lower tier than Dev" ] || cf "(ablation) QA moved to the Light row reads: '$(_tier_problems "$SB_TMP/low.md" | tr '\n' ';')'"
    awk '/^\| \*\*Normal\*\* \|/ { sub(/, QA/, "") } { print }' "$doc" > "$SB_TMP/none.md"
    case "$(_tier_problems "$SB_TMP/none.md")" in *"QA is in 0 tier row(s)"*) ;; *) cf "(ablation) QA dropped from the table is not reported" ;; esac
  fi
  finish "$L"
}

# =============================================================================
# CASE — A WORKER THAT SAYS `model: inherit` IS SET, AND REPORTED, LIKE ANY OTHER PIN.
# The state the kit ships, and the one a project is in when it has taken the kit's copy of a file it had set.
#   (blank)  every worker `inherit`, the ladder blank, no record: nothing is compared and nothing disagrees;
#   (class)  --class dev writes Dev's pin and row and leaves the other workers `inherit`;
#   (all)    --all leaves no worker `inherit`, and the ladder and the pins agree;
#   (taken)  the ladder filled, dev-worker.md back to `inherit`: the one disagreement named is that file's;
#   (chosen) `inherit` given as the model on purpose is written to the row and the pin, and they agree.
# =============================================================================
case_a_worker_pin_that_says_inherit_is_set_and_reported_like_any_other() {
  cf_reset
  make_sandbox
  local L="a leaf worker that says 'model: inherit' is no disagreement while the ladder is blank, is rewritten by set-models.sh --class and --all, and is named against a filled ladder row that says otherwise"
  local ad lad f out rc
  local _seeded; _seeded="$(_seed_provisioning_sandbox)" || _fixture_die "_seed_provisioning_sandbox died; its message is above"; read -r ad lad <<<"$_seeded"
  if [ -z "$ad" ] || [ ! -f "$SB_WORK/scripts/set-models.sh" ]; then skp "$L" "no .claude/agents, orchestrator.md or set-models.sh in the real tree"; teardown; return; fi
  _inh() { awk '/^model:/ { print "model: inherit"; next } { print }' "$1" > "$1.new" && mv "$1.new" "$1"; grep -qx 'model: inherit' "$1" || _fixture_die "$1 did not take 'model: inherit'"; }
  _drift() { bash -c '. "$1/scripts/lib/model-pins.sh"; kit_model_drift "$1"' _ "$SB_WORK" 2>&1; }
  rm -f "$SB_WORK/.claude/model-pins.record"
  for f in "$ad"/*.md; do _inh "$f"; done

  out="$(_drift)"
  case "$out" in *"⚠"*) cf "(blank) a disagreement is reported: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  case "$out" in *"0 pin field(s) compared with the ladder"*"nothing was compared"*) ;; *) cf "(blank) the report does not say that nothing was compared: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac

  rc=0; out="$( cd "$SB_WORK" && ./scripts/set-models.sh --class dev --model test-model --effort medium 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] && grep -qx 'model: test-model' "$ad/dev-worker.md" && [ "$(_model_ladder_row "$lad" Dev)" = test-model ] \
    || cf "(class) --class dev exited $rc and did not write the pin and the row: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  for f in "$ad"/*.md; do [ "${f##*/}" = dev-worker.md ] || grep -qx 'model: inherit' "$f" || cf "(class) --class dev changed ${f##*/}"; done

  rc=0; out="$( cd "$SB_WORK" && ./scripts/set-models.sh --all --model test-model --effort medium 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(all) --all exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  grep -lx 'model: inherit' "$ad"/*.md >/dev/null 2>&1 && cf "(all) a worker still says inherit: $(grep -lx 'model: inherit' "$ad"/*.md | tr '\n' ' ')"
  case "$(_drift)" in *"⚠"*) cf "(all) the ladder and the pins disagree after --all" ;; esac

  _inh "$ad/dev-worker.md"; out="$(_drift | grep '⚠')"
  case "$out" in *"dev-worker.md model: the pin says 'inherit', the ladder's Dev row says 'test-model'"*) ;; *) cf "(taken) the kit's copy taken over a set pin is not named: '$out'" ;; esac
  [ "$(printf '%s\n' "$out" | grep -c .)" -eq 1 ] || cf "(taken) more than that one file is named: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"

  rc=0; ( cd "$SB_WORK" && ./scripts/set-models.sh --class dev --model inherit --effort medium ) >/dev/null 2>&1 || rc=$?
  [ "$rc" -eq 0 ] && [ "$(_model_ladder_row "$lad" Dev)" = inherit ] || cf "(chosen) --model inherit exited $rc and the Dev row reads '$(_model_ladder_row "$lad" Dev)'"
  case "$(_drift)" in *"⚠"*) cf "(chosen) inherit in both places is reported as a disagreement" ;; esac
  unset -f _inh _drift
  finish "$L"
  teardown
}

# =============================================================================
# CASE — model-pins.sh's `optional` flag and the pin files' own DELETE-IF-UNUSED header are ONE fact.
#
# model-pins.sh's KIT_MODEL_CLASS_MAP flags a class `optional` so a project that deleted its pin
# file is not reported as damage; a pin file declares the same fact in its header as
# KIT-DISPOSITION: DELETE-IF-UNUSED. Two declarations of one fact drift, so the set of pin files
# whose header declares it must EQUAL the set of classes flagged `optional`.
#
# Both sets are derived from the SHIPPED tree before anything is transformed (a sandbox copy or an
# adopted tree may have deleted the very file whose absence is legitimate), by the declaration form
# check-board.sh arm [g] reads. The comparison is run three times: on the shipped tree (equal), on a
# copy of the agents directory with the marker added to one more pin (the header side moved alone),
# and with the flag stripped from the map (the map side moved alone) — each of the last two must
# be reported, or the comparison has no power.
# =============================================================================
_optional_pin_tie() {   # <agents dir> [strip] -> differences between the two sets, or nothing
  local ad="$1" strip="${2:-}" f declared="" optional=""
  local decl='^[[:space:]]*(#|<!--|//|--)?[[:space:]]*KIT-DISPOSITION:[[:space:]]*DELETE-IF-UNUSED([^A-Za-z0-9_]|$)'
  for f in "$ad"/*.md; do
    [ -e "$f" ] || continue
    if grep -E "$decl" "$f" >/dev/null 2>&1; then declared="${declared}$(basename "$f")"$'\n'; fi
  done
  optional="$( . "$REAL_SCRIPTS/lib/model-pins.sh"
    [ -z "$strip" ] || KIT_MODEL_CLASS_MAP="$(printf '%s\n' "$KIT_MODEL_CLASS_MAP" | sed 's/:optional$/:/')"
    for c in $KIT_MODEL_CLASSES; do
      if kit_model_class_optional "$c"; then kit_model_class_pin "$c"; fi
    done )"
  diff <(printf '%s' "$declared" | sort) <(printf '%s\n' "$optional" | sed '/^$/d' | sort) 2>&1 || true
}

case_optional_model_classes_match_the_pin_files_declaring_delete_if_unused() {
  cf_reset
  make_sandbox
  local ad="" d lived_why got
  for d in "$REAL_REPO_ROOT/_claude/agents" "$REAL_REPO_ROOT/.claude/agents"; do
    [ -d "$d" ] && ad="$d"
  done
  if [ -z "$ad" ]; then skp "optional model classes match the DELETE-IF-UNUSED pin files" "no agents/ directory"; teardown; return; fi
  lived_why="$(_tree_has_lived)"
  if [ -n "$lived_why" ]; then
    skp_lived "optional model classes match the DELETE-IF-UNUSED pin files" "$lived_why"; teardown; return
  fi

  # (a) THE SHIPPED TREE: the two sets are equal.
  got="$(_optional_pin_tie "$ad")"
  [ -z "$got" ] \
    || cf "(a) the pin files that declare DELETE-IF-UNUSED and the classes model-pins.sh flags optional differ: $(printf '%s' "$got" | tr '\n' '|')"

  # (b) THE HEADER SIDE MOVES ALONE: another pin file gains the declaration.
  local scratch="$SB_TMP/agents-b" other=""
  cp -R "$ad" "$scratch"
  for d in "$scratch"/*.md; do
    grep -E '^[[:space:]]*(#|<!--|//|--)?[[:space:]]*KIT-DISPOSITION:' "$d" >/dev/null 2>&1 && continue
    other="$d"; break
  done
  [ -n "$other" ] || _fixture_die "case_optional_model_classes_match_the_pin_files_declaring_delete_if_unused: every pin file already declares a disposition, so there is none to add the marker to."
  printf '<!-- KIT-DISPOSITION: DELETE-IF-UNUSED — test marker -->\n' >> "$other"
  got="$(_optional_pin_tie "$scratch")"
  [ -n "$got" ] \
    || cf "(b) a pin file gained the DELETE-IF-UNUSED header and the class map did not, and the comparison reported nothing — it cannot tell the two declarations apart"

  # (c) THE MAP SIDE MOVES ALONE: the flag is dropped from the map.
  got="$(_optional_pin_tie "$ad" strip)"
  [ -n "$got" ] \
    || cf "(c) the optional flag was dropped from the class map while the pin file still declares DELETE-IF-UNUSED, and the comparison reported nothing"

  finish "the pin files that declare DELETE-IF-UNUSED are exactly the classes model-pins.sh flags optional; adding the header to another pin, or dropping the flag, is reported"
  teardown
}

# =============================================================================
# CASE — A LADDER CELL READS A PIPE WRITTEN `\|` INSIDE ITS CELL, WITH THE SHARED CELL READER.
#
# kit_model_ladder_cell split the ladder row on every `|`, so a `\|` (a literal pipe in markdown) moved every
# column after it: a filled QA row read as unfilled, and the drift check (check-board.sh arm [s]) then had
# nothing to compare. The row is now split by lib/board-properties.sh's bp_cells, the reader the board
# properties and the landing's table reader already share: a third copy of the splitter would be the one
# that disagrees. Each row has one fixed answer. A cell holding `opus \| sonnet` reads whole, as `opus | sonnet`
# (the markdown reading; it then differs from any single pin, which the drift check reports). The
# `<fill in…>` rule and the label match are unchanged: their rows are the control.
# Ablation, per check, on a copy of lib/: the splitter put back to a plain `|` split must fail the QA rows,
# and the `<fill in` rule removed must fail the unfilled row.
# =============================================================================
case_model_ladder_cell_reads_an_escaped_pipe_inside_its_cell() {
  cf_reset
  local lib="$REAL_SCRIPTS/lib/model-pins.sh" d doc rows row lab fld want got bad
  [ -f "$lib" ] || _fixture_die "case_model_ladder_cell_reads_an_escaped_pipe_inside_its_cell: no lib/model-pins.sh at $lib"
  d="$(mktemp -d)"; _scratch_register "$d"; doc="$d/orchestrator.md"
  cat > "$doc" <<'LADDER'
| Work class | Model | Effort |
| --- | --- | --- |
| **Dev** | `sonnet` | `medium` default; `low` \| `high` for hard work |
| **QA** | `opus \| sonnet` | `high` |
| **Cleanup / classifier** | `haiku` | `low` |
| **Spike / probe** | `<fill in>` | `<fill in>` |
LADDER
  rows='Dev@model@sonnet
Dev@effort@medium
QA@model@opus | sonnet
QA@effort@high
Cleanup / classifier@model@haiku
Cleanup / classifier@effort@low
Spike / probe@model@
Spike / probe@effort@
No such class@model@'
  _lc_bad() {   # <model-pins.sh> -> the rows it reads wrongly, one per line
    local l="$1" r a f w g
    while IFS='@' read -r a f w; do
      g="$( . "$l" 2>/dev/null; kit_model_ladder_cell "$doc" "$a" "$f" 2>&1 )"
      [ "$g" = "$w" ] || printf '%s %s: read "%s", wanted "%s"\n' "$a" "$f" "$g" "$w"
    done <<< "$rows"
  }
  bad="$(_lc_bad "$lib")"
  [ -z "$bad" ] || cf "kit_model_ladder_cell misreads a ladder row: $(printf '%s' "$bad" | tr '\n' ';')"
  # The reader is the shared one: no splitter of its own in the function.
  got="$(sed -n '/^kit_model_ladder_cell() {/,/^}/p' "$lib")"
  [ -n "$got" ] || _fixture_die "case_model_ladder_cell_reads_an_escaped_pipe_inside_its_cell: no kit_model_ladder_cell in $lib"
  case "$got" in *bp_cells*) ;; *) cf "kit_model_ladder_cell does not call bp_cells, the shared cell reader" ;; esac
  case "$got" in *"-F'|'"*|*'split('*) cf "kit_model_ladder_cell carries a splitter of its own" ;; esac

  # ABLATION, on a copy of lib/ (model-pins.sh sources its sibling board-properties.sh by its own path).
  cp -R "$REAL_SCRIPTS/lib" "$d/lib"
  sed 's/bp_cells(\$0, f)/split($0, f, "|")/' "$lib" > "$d/lib/model-pins.sh"
  if cmp -s "$d/lib/model-pins.sh" "$lib"; then cf "(ablation) 'bp_cells(\$0, f)' is not in kit_model_ladder_cell — re-anchor this case"
  else
    bad="$(_lc_bad "$d/lib/model-pins.sh")"
    case "$bad" in *"QA model"*) ;; *) cf "(ablation) with a plain | split put back, the QA model row still read right: '$bad' — the case cannot see the splitter" ;; esac
  fi
  sed 's|v !~ /^<fill in/|1|' "$lib" > "$d/lib/model-pins.sh"
  if cmp -s "$d/lib/model-pins.sh" "$lib"; then cf "(ablation) the '<fill in' rule is not in kit_model_ladder_cell — re-anchor this case"
  else
    bad="$(_lc_bad "$d/lib/model-pins.sh")"
    case "$bad" in *"Spike / probe model"*) ;; *) cf "(ablation) with the <fill in rule removed, the unfilled row still read empty: '$bad' — the case cannot see that rule" ;; esac
  fi
  rm -rf "$d"
  unset -f _lc_bad
  finish "kit_model_ladder_cell reads a pipe written \\| inside its cell with the shared bp_cells (opus \\| sonnet reads whole), still reads a plain cell, an unfilled cell as nothing and an absent label as nothing, and each check is ablation-proven"
}

# =============================================================================
# _seed_provisioning_sandbox — the fixture scripts/set-models.sh and the adopted-tree branch of
# case_agent_model_pins_match_their_declaration both need: .claude/agents/*.md, .claude/roles/
# orchestrator.md (the contract and its effort rider), process/MODELS.md (the ladder itself) and
# .claude/workflows/{wave,tranche}-runner.js, copied from the REAL tree (never
# hand-typed — a hand-typed fixture proves nothing about the shape the real files actually have)
# into a fresh make_sandbox. Requires SB_WORK to exist (call make_sandbox first). Echoes the
# absolute paths "AGENTS_DIR LADDER" on success (LADDER is process/MODELS.md; the role doc is
# $SB_WORK/.claude/roles/orchestrator.md), or nothing if the real tree carries none of
# .claude//_claude — the caller SKIPs on empty, exactly as the two callers of _tree_has_lived do.
# A real tree with the role doc and no process/MODELS.md is a fixture death, not a skip: the ladder's home is the kit's.
# The caller reads it through $( ), where a fixture death ends only the subshell and leaves the same
# empty output, so the caller checks the status: dead is not absent.
#
# THE SHAPE IS COPIED; THE MODEL STATE IS WRITTEN. A tree that used set-models.sh carries a filled
# ladder, other pins and other runner defaults, and a case that inherited them would test that
# tree's choices. So the copy is followed by a reset to one known state, asserted to have taken:
# every ladder row's Model and Effort cells unfilled, every pin `seed-model`/`seed-effort`, both
# runners' defaults `seed-model`/`seed-effort`. The reset is this file's own, never set-models.sh.
# =============================================================================
_seed_provisioning_sandbox() {
  local src="" d
  for d in "$REAL_REPO_ROOT/_claude" "$REAL_REPO_ROOT/.claude"; do
    [ -d "$d/agents" ] && [ -f "$d/roles/orchestrator.md" ] && src="$d"
  done
  [ -n "$src" ] || return 0
  [ -f "$REAL_REPO_ROOT/process/MODELS.md" ] || _fixture_die "_seed_provisioning_sandbox: the real tree has $src/roles/orchestrator.md and no process/MODELS.md, the ladder's home"

  mkdir -p "$SB_WORK/.claude/agents" "$SB_WORK/.claude/roles" "$SB_WORK/.claude/workflows" "$SB_WORK/process"
  cp "$src/agents"/*.md "$SB_WORK/.claude/agents/" 2>/dev/null
  cp "$src/roles/orchestrator.md" "$SB_WORK/.claude/roles/orchestrator.md"
  cp "$REAL_REPO_ROOT/process/MODELS.md" "$SB_WORK/process/MODELS.md"
  local rf f label
  for rf in wave-runner.js tranche-runner.js; do
    [ -f "$src/workflows/$rf" ] && cp "$src/workflows/$rf" "$SB_WORK/.claude/workflows/$rf"
  done
  _reset_model_state "$SB_WORK/.claude" "$SB_WORK/process/MODELS.md"
  printf '%s %s' "$SB_WORK/.claude/agents" "$SB_WORK/process/MODELS.md"
}

# _reset_model_state <.claude dir> <ladder file> — write the known model state described above, and die if any
# of it did not take. The checks read the planted structure: a ladder row's cells, a pin's own
# line, a runner's own default line.
_reset_model_state() {
  local cdir="$1" lad="$2" f label rf row
  for f in "$cdir"/agents/*.md; do
    [ -e "$f" ] || continue
    awk '/^model:/{print "model: seed-model"; next} /^effort:/{print "effort: seed-effort"; next} {print}' "$f" > "$f.new" && mv "$f.new" "$f"
    grep -qx 'model: seed-model' "$f" || _fixture_die "_reset_model_state: $f carries no 'model:' line to reset"
  done
  for label in "Orchestrator" "Refactorer" "PM-hat mint" "Spike / probe" "Dev" "QA" "XS / mechanical" "Cleanup / classifier"; do
    # The Refactorer row goes with the role when a project removes it.
    [ "$label" = Refactorer ] && _member_removed .claude/roles/refactorer.md && continue
    _blank_ladder_row "$lad" "$label"
    row="$(grep -E "^\| \*\*${label}" "$lad")"
    [[ "$row" =~ ^[^|]*\|[^|]*\|[[:space:]]*\`\<fill\ in[^\`]*\`[[:space:]]*\|[[:space:]]*\`\<fill\ in ]] \
      || _fixture_die "_reset_model_state: the ladder's '$label' row did not return to unfilled cells"
  done
  for rf in wave-runner.js tranche-runner.js; do
    [ -f "$cdir/workflows/$rf" ] || continue
    _set_runner_defaults "$cdir/workflows/$rf" seed-model seed-effort
  done
}

# _set_runner_defaults <runner.js> <model> <effort> — a TEST-ONLY writer of the two fallback lines
# (`defaultModel:  ARGS.defaultModel  || '<value>',`), asserted to have taken.
_set_runner_defaults() {
  local rf="$1"
  sed -e "/defaultModel:.*||/s/||[[:space:]]*'[^']*'/|| '$2'/" -e "/defaultEffort:.*||/s/||[[:space:]]*'[^']*'/|| '$3'/" "$rf" > "$rf.new" && mv "$rf.new" "$rf"
  grep -qE "defaultModel:.*\|\| '$2'" "$rf" && grep -qE "defaultEffort:.*\|\| '$3'" "$rf" \
    || _fixture_die "_set_runner_defaults: $rf's defaultModel/defaultEffort fallback lines did not take '$2'/'$3'"
}

# _blank_ladder_row <ladder file> <label> — the inverse of _fill_ladder_row: the row's
# Model and Effort cells return to `<fill in>`, whatever they held; the trailing prose is kept.
_blank_ladder_row() {
  local doc="$1" label="$2"
  awk -F'|' -v OFS='|' -v want="| **${label}" '
    index($0, want) == 1 {
      for (i = 3; i <= 4; i++) {
        if (match($i, /`[^`]*`/)) $i = substr($i, 1, RSTART - 1) "`<fill in>`" substr($i, RSTART + RLENGTH)
        else $i = " `<fill in>` "   # a cell a fill wrote as prose (DECLARED NONE — …) holds no backtick to replace
      }
    }
    { print }
  ' "$doc" > "$doc.new" && mv "$doc.new" "$doc"
}

# _fill_ladder_row <ladder file> <label> <model> <effort> — a TEST-ONLY filler, deliberately
# NOT scripts/set-models.sh: a fixture built with the tool under test would make a broken tool build
# its own passing fixture. Same literal-substring shape as set-models.sh's kit_set_ladder_row, typed
# fresh here so the two cannot share a bug.
_fill_ladder_row() {
  local doc="$1" label="$2" model="$3" effort="$4"
  awk -v want="| **${label}" -v m="$model" -v e="$effort" '
    function fill(line, val,    pre, post, p1, p2, tok) {
      p1 = index(line, "`<fill in")
      if (p1 == 0) return line
      p2 = index(substr(line, p1 + 1), "`")
      tok = substr(line, p1, p2 + 1)
      pre = substr(line, 1, p1 - 1)
      post = substr(line, p1 + length(tok))
      return pre "`" val "`" post
    }
    {
      if (index($0, want) == 1) { $0 = fill($0, m); $0 = fill($0, e) }
      print
    }
  ' "$doc" > "$doc.new" && mv "$doc.new" "$doc"
}

# =============================================================================
# CASE — THE ADOPTED-TREE LADDER CHECK, DRIVEN OVER A SANDBOX FIXTURE.
#
# case_agent_model_pins_match_their_declaration reads REAL_REPO_ROOT, so its adopted-tree branch
# is dead code as far as an ordinary suite run (from the shipped tree) is concerned. This drives
# _model_pins_vs_ladder directly against three sandbox shapes, so the branch's own behaviour is
# asserted rather than merely reachable:
#   (a) every pin moved to one model, ladder still unfilled -> nothing checked, na > 0 (N/A upstream)
#   (b) a ratified ladder matching the pins exactly -> every named class checked, none flagged
#   (c) one row disagreeing with its pin -> that class is flagged, and only that one
# =============================================================================
case_model_pins_vs_own_ladder() {
  cf_reset
  make_sandbox
  local ad lad
  local _seeded; _seeded="$(_seed_provisioning_sandbox)" || _fixture_die "_seed_provisioning_sandbox died; its message is above"; read -r ad lad <<<"$_seeded"
  if [ -z "$ad" ]; then skp "the adopted-tree ladder check, driven over a sandbox" "no .claude/agents + roles/orchestrator.md in the real tree"; teardown; return; fi

  local failures=""

  # (a) UNIFORM PIN, UNFILLED LADDER — every worker pinned to one model, the ladder left unfilled. Every *-worker.md forced to one
  #     model; process/MODELS.md is left exactly as shipped (every row still `<fill in>`).
  local f
  for f in "$ad"/*.md; do
    awk '/^model:/{print "model: sonnet"; next} /^effort:/{print "effort: medium"; next} {print}' "$f" > "$f.new" && mv "$f.new" "$f"
  done
  local checked na
  cf_reset
  _run_model_pins_vs_ladder "$ad" "$lad"; checked="$MPL_CHECKED"; na="$MPL_NA"
  { [ "$checked" -eq 0 ] && [ "$na" -gt 0 ] && [ -z "$_cf" ]; } \
    || failures="$failures (a) uniform-pin/unfilled-ladder: checked=$checked na=$na cf='$_cf', want checked=0 na>0 cf=''."

  # (b) A RATIFIED LADDER MATCHING THE PINS EXACTLY. dev-worker.md is already `sonnet`/`medium`
  #     from (a); fill the Dev row to match, leave the rest unfilled so this arm's checked/na
  #     split proves the LOOP, not just one row.
  _fill_ladder_row "$lad" "Dev" "sonnet" "medium"
  cf_reset
  _run_model_pins_vs_ladder "$ad" "$lad"; checked="$MPL_CHECKED"; na="$MPL_NA"
  { [ "$checked" -eq 1 ] && [ -z "$_cf" ]; } \
    || failures="$failures (b) ratified-and-matching: checked=$checked cf='$_cf', want checked=1 cf=''."

  # (c) A MISMATCH — move the ladder's QA row to a DIFFERENT model than qa-worker.md's pin
  #     (still sonnet/medium from (a)); the check must name the class, never pass silently.
  _fill_ladder_row "$lad" "QA" "opus" "high"
  cf_reset
  _run_model_pins_vs_ladder "$ad" "$lad"; checked="$MPL_CHECKED"; na="$MPL_NA"
  case "$_cf" in
    *"'QA'"*"opus"*"sonnet"*) : ;;
    *) failures="$failures (c) a QA row (opus) disagreeing with qa-worker.md's pin (sonnet) was not reported by name: cf='$_cf'." ;;
  esac

  cf_reset
  [ -z "$failures" ] || cf "$failures"
  finish "the adopted-tree ladder check: (a) unfilled ladder reads nothing to check, (b) a matching ratified row is silent, (c) a mismatched row is named"
  teardown
}

# =============================================================================
# CASE — `set-models.sh --class` REWRITES EXACTLY THE NAMED CLASS'S PIN AND ITS LADDER ROW,
# AND NOTHING ELSE.
#
# RED FIRST: fails if the script is absent, if it exits nonzero, if it misses either write, or
# if it touches ANY other agent pin file, any OTHER ladder row, or either workflow runner. A
# snapshot of the whole .claude/ tree is taken before the call and diffed after, so "nothing
# else changed" is a property of the WHOLE TREE, not a re-check of the files this case thought
# to name.
# =============================================================================
case_set_models_class_rewrites_pin_and_ladder_only() {
  cf_reset
  make_sandbox
  local ad lad
  local _seeded; _seeded="$(_seed_provisioning_sandbox)" || _fixture_die "_seed_provisioning_sandbox died; its message is above"; read -r ad lad <<<"$_seeded"
  if [ -z "$ad" ]; then skp "set-models.sh --class rewrites exactly its pin and ladder row" "no .claude/agents + roles/orchestrator.md in the real tree"; teardown; return; fi
  local sm="$SB_WORK/scripts/set-models.sh"
  [ -x "$sm" ] || { cf "scripts/set-models.sh is absent or not executable — the kit ships it"; finish "set-models.sh --class rewrites exactly its pin and ladder row"; teardown; return; }

  # THE EXPECTED TREE: a snapshot of .claude/ BEFORE the call, with exactly the two files this
  # call should touch pre-patched to their expected AFTER values (using this same file's own
  # test-only _fill_ladder_row / an inline awk, never scripts/set-models.sh itself — a broken
  # tool must not be able to build its own passing expectation). Diffing the REAL post-call tree
  # against this expected tree makes "nothing else changed" a property of the whole tree.
  # The ladder is process/MODELS.md, outside .claude/: its expected copy sits beside the tree's, and the role doc
  # (.claude/roles/orchestrator.md, the contract and its rider) is in the tree, so the diff proves it untouched.
  local expected="$SB_TMP/claude.expected" exp_lad="$SB_TMP/MODELS.expected"
  cp -R "$SB_WORK/.claude" "$expected"; cp "$lad" "$exp_lad"
  awk '/^model:/{print "model: test-model-x"; next} /^effort:/{print "effort: xhigh"; next} {print}' \
    "$expected/agents/dev-worker.md" > "$expected/agents/dev-worker.md.new" && mv "$expected/agents/dev-worker.md.new" "$expected/agents/dev-worker.md"
  _fill_ladder_row "$exp_lad" "Dev" "test-model-x" "xhigh"

  local out rc
  out="$( cd "$SB_WORK" && ./scripts/set-models.sh --class dev --model test-model-x --effort xhigh 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "exited $rc, want 0: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"

  grep -qx 'model: test-model-x' "$ad/dev-worker.md" && grep -qx 'effort: xhigh' "$ad/dev-worker.md" \
    || cf "dev-worker.md was not rewritten to model=test-model-x effort=xhigh: $(grep -E '^model:|^effort:' "$ad/dev-worker.md" 2>/dev/null | tr '\n' ' ')"
  grep -qF '| **Dev** | `test-model-x` | `xhigh`' "$lad" \
    || cf "process/MODELS.md's Dev row was not rewritten: $(grep '^| \*\*Dev\*\*' "$lad" 2>/dev/null)"

  # The record set-models.sh keeps beside the pins is the one other file the call writes: its body
  # is asserted by hand here, and the whole-tree diff leaves it out.
  local d; d="$(diff -r -x model-pins.record "$expected" "$SB_WORK/.claude" 2>&1)"
  [ -z "$d" ] \
    || cf "the tree differs from EXACTLY dev-worker.md's pin changing (orchestrator.md is not written): $(printf '%s' "$d" | tr '\n' '|' | cut -c1-300)"
  d="$(diff "$exp_lad" "$lad" 2>&1)"
  [ -z "$d" ] || cf "process/MODELS.md differs from EXACTLY its Dev row changing: $(printf '%s' "$d" | tr '\n' '|' | cut -c1-300)"
  local recbody; recbody="$(grep -v '^#' "$SB_WORK/.claude/model-pins.record" 2>/dev/null)"
  [ "$recbody" = "$(printf 'dev-worker.md\ttest-model-x\txhigh')" ] \
    || cf "model-pins.record does not name exactly dev-worker.md at test-model-x/xhigh: $(printf '%s' "$recbody" | tr '\n' '|')"

  finish "set-models.sh --class dev rewrites dev-worker.md's pin and process/MODELS.md's Dev row, and no other file under .claude/ or of the ladder (orchestrator.md is left as it was)"
  teardown
}

# =============================================================================
# CASE — `set-models.sh --all` ALSO REWRITES BOTH WORKFLOW RUNNERS' DEFAULTS, AND LEAVES THE
# DEFINITION THE LADDER HAS NO ROW FOR (a parked or added role's) ALONE.
# =============================================================================
case_set_models_all_rewrites_runners_too() {
  cf_reset
  make_sandbox
  local ad lad
  local _seeded; _seeded="$(_seed_provisioning_sandbox)" || _fixture_die "_seed_provisioning_sandbox died; its message is above"; read -r ad lad <<<"$_seeded"
  if [ -z "$ad" ]; then skp "set-models.sh --all rewrites the runner defaults too" "no .claude/agents + roles/orchestrator.md in the real tree"; teardown; return; fi
  local sm="$SB_WORK/scripts/set-models.sh"
  [ -x "$sm" ] || { cf "scripts/set-models.sh is absent or not executable — the kit ships it"; finish "set-models.sh --all rewrites the runner defaults too"; teardown; return; }
  local wr="$SB_WORK/.claude/workflows/wave-runner.js" tr_="$SB_WORK/.claude/workflows/tranche-runner.js"
  if [ ! -f "$wr" ] || [ ! -f "$tr_" ]; then skp "set-models.sh --all rewrites the runner defaults too" "no .claude/workflows/{wave,tranche}-runner.js in the real tree"; teardown; return; fi

  printf -- '---\nname: off-ladder-worker\nmodel: sonnet\n---\nA role the ladder has no row for.\n' > "$ad/off-ladder-worker.md"
  local off_before; off_before="$(cat "$ad/off-ladder-worker.md")"

  local out rc
  out="$( cd "$SB_WORK" && ./scripts/set-models.sh --all --model test-all-model --effort xhigh 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "exited $rc, want 0: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"

  grep -q "'test-all-model'" "$wr" && grep -q "'test-all-model'" "$tr_" \
    || cf "wave-runner.js/tranche-runner.js defaultModel was not rewritten to 'test-all-model': $(grep defaultModel "$wr" "$tr_" 2>/dev/null | tr '\n' '|')"
  grep -q "'xhigh'" "$wr" && grep -q "'xhigh'" "$tr_" \
    || cf "wave-runner.js/tranche-runner.js defaultEffort was not rewritten to 'xhigh': $(grep defaultEffort "$wr" "$tr_" 2>/dev/null | tr '\n' '|')"
  # nothing the script did not write may still name a model: a phase's `model: '<tier>'` hint in a runner's meta
  # kept the seed tier after --all moved everything else
  grep -nE "model: '" "$wr" "$tr_" >/dev/null 2>&1 \
    && cf "a runner still carries a model hint the script does not write: $(grep -nE "model: '" "$wr" "$tr_" | cut -c1-120 | tr '\n' '|')"
  grep -qx 'model: test-all-model' "$ad/dev-worker.md" \
    || cf "dev-worker.md was not moved to test-all-model by --all"
  grep -qF '| **QA** | `test-all-model`' "$lad" \
    || cf "process/MODELS.md's QA row was not moved to test-all-model by --all"

  local recbody; recbody="$(grep -v '^#' "$SB_WORK/.claude/model-pins.record" 2>/dev/null)"
  case "$recbody" in *dev-worker.md$'\t'test-all-model$'\t'xhigh*) : ;; *) cf "model-pins.record does not record dev-worker.md at test-all-model/xhigh: $(printf '%s' "$recbody" | tr '\n' '|')" ;; esac
  case "$recbody" in *off-ladder-worker.md*) cf "model-pins.record names an off-ladder definition, which --all does not write" ;; esac

  [ "$off_before" = "$(cat "$ad/off-ladder-worker.md" 2>/dev/null)" ] \
    || cf "off-ladder-worker.md (a definition with no ladder row) was changed by --all, and it must not be"

  # (space) the same tree under a directory whose name holds a space: --runners and --all write there too
  # (an unquoted runner list read "<dir>/sp" and refused, naming that as the file to restore)
  local sp="$SB_TMP/sp ace" spo
  mkdir -p "$sp" && cp -R "$SB_WORK" "$sp/work"
  spo="$( cd "$sp/work" && ./scripts/set-models.sh --runners --model sp-model --effort xhigh 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(space) --runners in a path with a space exited $rc, want 0: $(printf '%s' "$spo" | tr '\n' '|' | cut -c1-240)"
  grep -q "'sp-model'" "$sp/work/.claude/workflows/wave-runner.js" && grep -q "'sp-model'" "$sp/work/.claude/workflows/tranche-runner.js" \
    || cf "(space) the runners were not rewritten to 'sp-model'"
  spo="$( cd "$sp/work" && ./scripts/set-models.sh --all --model sp-all --effort xhigh 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(space) --all in a path with a space exited $rc, want 0: $(printf '%s' "$spo" | tr '\n' '|' | cut -c1-240)"
  grep -qx 'model: sp-all' "$sp/work/.claude/agents/dev-worker.md" || cf "(space) --all did not write dev-worker.md"
  rm -f "$sp/work/.claude/workflows/wave-runner.js"
  spo="$( cd "$sp/work" && ./scripts/set-models.sh --runners --model sp-x --effort xhigh 2>&1 )"; rc=$?
  printf '%s\n' "$spo" | grep -F "$sp/work/.claude/workflows/wave-runner.js does not exist" >/dev/null \
    || cf "(space) a missing runner's refusal does not name its whole path: $(printf '%s' "$spo" | tr '\n' '|' | cut -c1-240)"

  finish "set-models.sh --all rewrites every ladder class's pin and row plus both runners' defaults, leaves the parked (off-ladder) role alone, and works in a path with a space"
  teardown
}

# =============================================================================
# CASE — `set-models.sh --class <unknown>` REFUSES: nonzero exit, ONE progress record carrying
# refusal=, and NO FILE under .claude/ changed. A script that guessed at an unknown class, or wrote
# partial output before checking, would fail the "no file changed" half.
# =============================================================================
case_set_models_unknown_class_refuses() {
  cf_reset
  make_sandbox
  local ad lad
  local _seeded; _seeded="$(_seed_provisioning_sandbox)" || _fixture_die "_seed_provisioning_sandbox died; its message is above"; read -r ad lad <<<"$_seeded"
  if [ -z "$ad" ]; then skp "set-models.sh refuses an unknown class, countably and without writing" "no .claude/agents + roles/orchestrator.md in the real tree"; teardown; return; fi
  local sm="$SB_WORK/scripts/set-models.sh"
  [ -x "$sm" ] || { cf "scripts/set-models.sh is absent or not executable — the kit ships it"; finish "set-models.sh refuses an unknown class, countably and without writing"; teardown; return; }

  local snapshot="$SB_TMP/claude.before2"
  cp -R "$SB_WORK/.claude" "$snapshot"; cp "$lad" "$SB_TMP/ladder.before2"

  local out rc
  out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-unknown" ./scripts/set-models.sh --class not-a-real-class --model x --effort high 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "an unknown class exited 0"
  case "$out" in
    *not-a-real-class*) : ;;
    *) cf "the refusal does not name the unknown class: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;;
  esac
  [ -n "$(cat "$SB_TMP/rec-unknown"/*.tsv 2>/dev/null)" ] \
    || cf "no progress record was written for the refusal"
  grep -q 'refusal=' "$SB_TMP/rec-unknown"/*.tsv 2>/dev/null \
    || cf "the refusal's record carries no refusal= extra: $(cat "$SB_TMP/rec-unknown"/*.tsv 2>/dev/null)"

  local d; d="$(diff -r "$snapshot" "$SB_WORK/.claude" 2>&1)"
  [ -z "$d" ] \
    || cf "an unknown class still changed a file under .claude/: $(printf '%s' "$d" | tr '\n' '|' | cut -c1-300)"
  cmp -s "$SB_TMP/ladder.before2" "$lad" || cf "an unknown class still changed process/MODELS.md"

  # (slug) --class takes the slug --list prints, never the ladder row's own name, and --help says so
  out="$( cd "$SB_WORK" && ./scripts/set-models.sh --class 'PM-hat mint' --model x --effort high 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(slug) the ladder row's name 'PM-hat mint' was accepted as a class"
  ( cd "$SB_WORK" && ./scripts/set-models.sh --list 2>&1 ) | grep -E '^pm-mint[[:space:]]' >/dev/null \
    || cf "(slug) --list does not print the slug pm-mint"
  out="$( cd "$SB_WORK" && ./scripts/set-models.sh --help 2>&1 )"
  printf '%s\n' "$out" | grep -F 'the slug `--list` prints' >/dev/null \
    || cf "(slug) --help does not say --class takes the slug --list prints"
  printf '%s\n' "$out" | grep -F 'exactly as the ladder row names it' >/dev/null \
    && cf "(slug) --help still says --class takes the ladder row's name, which is refused"

  finish "set-models.sh --class <unknown> exits nonzero, names the class, writes one refusal= progress record and changes no file, and --help says --class takes the slug --list prints"
  teardown
}

# =============================================================================
# CASE — `set-models.sh --all` ON A PROJECT THAT REMOVED THE REFACTORER (a DELETE-IF-UNUSED member)
# succeeds and leaves the ladder and the remaining pins agreeing; and it is ALL-OR-NOTHING: one
# unwritable target (a pin with no model:/effort: pair) refuses before any file changes.
#   (a) refactorer-worker.md deleted: --all exits 0, says the Refactorer was skipped, removes its
#       blank ladder row, and every remaining class's pin matches its ladder row;
#   (b) dev-worker.md stripped of its pair: --all refuses and the whole .claude/ tree is unchanged.
# RED FIRST: (a) exits nonzero at the missing pin after rewriting the ladder rows; (b) leaves the
# ladder rows rewritten.
# =============================================================================
case_set_models_all_skips_a_removed_role_and_writes_nothing_on_refusal() {
  cf_reset
  make_sandbox
  local ad lad
  local _seeded; _seeded="$(_seed_provisioning_sandbox)" || _fixture_die "_seed_provisioning_sandbox died; its message is above"; read -r ad lad <<<"$_seeded"
  if [ -z "$ad" ]; then skp "set-models.sh --all skips a removed role and is all-or-nothing" "no .claude/agents + roles/orchestrator.md in the real tree"; teardown; return; fi
  local sm="$SB_WORK/scripts/set-models.sh"
  [ -x "$sm" ] || { cf "scripts/set-models.sh is absent or not executable — the kit ships it"; finish "set-models.sh --all skips a removed role and is all-or-nothing"; teardown; return; }
  [ -f "$ad/refactorer-worker.md" ] || { skp "set-models.sh --all skips a removed role and is all-or-nothing" "this tree ships no refactorer-worker.md"; teardown; return; }
  local out rc
  # (b) first, on the full tree: a pin the script cannot rewrite refuses before ANY write.
  local snapshot="$SB_TMP/claude.before-b"
  cp "$ad/dev-worker.md" "$SB_TMP/dev-worker.orig"
  awk '!/^model:/' "$ad/dev-worker.md" > "$ad/dev-worker.md.new" && mv "$ad/dev-worker.md.new" "$ad/dev-worker.md"
  cp -R "$SB_WORK/.claude" "$snapshot"; cp "$lad" "$SB_TMP/ladder.before-b"
  out="$( cd "$SB_WORK" && ./scripts/set-models.sh --all --model m-b --effort xhigh 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(b) --all over a pin with no model: line exited 0"
  local d; d="$(diff -r "$snapshot" "$SB_WORK/.claude" 2>&1)"
  [ -z "$d" ] || cf "(b) the refused --all still changed files: $(printf '%s' "$d" | tr '\n' '|' | cut -c1-300)"
  cmp -s "$SB_TMP/ladder.before-b" "$lad" || cf "(b) the refused --all still changed process/MODELS.md"
  cp "$SB_TMP/dev-worker.orig" "$ad/dev-worker.md"

  # (a) the project removed the Refactorer role.
  rm -f "$ad/refactorer-worker.md"
  local refrow; refrow="$(grep -E '^\| \*\*Refactorer' "$lad")"
  out="$( cd "$SB_WORK" && ./scripts/set-models.sh --all --model m-a --effort medium 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(a) --all exited $rc with the Refactorer removed: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s' "$out" | grep -i 'refactorer' | grep -i 'skipped' >/dev/null \
    || cf "(a) --all does not say it skipped the removed Refactorer: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  [ -n "$refrow" ] || cf "(a) the fixture's Refactorer ladder row is absent before the run"
  grep -qE '^\| \*\*Refactorer' "$lad" && cf "(a) the removed role's blank ladder row is still in the ladder"
  printf '%s' "$out" | grep -i 'refactorer' | grep -i 'row' | grep -i 'removed' >/dev/null \
    || cf "(a) --all does not say it removed the blank Refactorer ladder row: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  grep -qx 'model: m-a' "$ad/dev-worker.md" || cf "(a) dev-worker.md was not moved to m-a"
  _run_model_pins_vs_ladder "$ad" "$lad"
  [ "${MPL_CHECKED:-0}" -ge 1 ] || cf "(a) the ladder/pin comparison checked no class"
  [ -f "$ad/refactorer-worker.md" ] && cf "(a) --all recreated the removed pin file"

  finish "set-models.sh --all with the Refactorer removed exits 0, says it skipped the Refactorer, removes its blank ladder row and leaves the ladder and every remaining pin agreeing; a pin it cannot rewrite refuses before any file changes"
  teardown
}

# =============================================================================
# CASE — A REMOVED ROLE'S LADDER ROW IS DELETED WHILE BLANK AND KEPT ONCE FILLED.
#   (a) Refactorer pin removed, its row blank: --all deletes that row only, writes the other rows,
#       says so, and a second --all changes nothing;
#   (b) the same removal with the row already filled: the row stays, byte for byte, and the output
#       reports it as left.
# RED FIRST: (a) finds the blank row still in the ladder.
# =============================================================================
case_set_models_removed_role_ladder_row_goes_only_while_blank() {
  cf_reset
  make_sandbox
  local ad lad
  local _seeded; _seeded="$(_seed_provisioning_sandbox)" || _fixture_die "_seed_provisioning_sandbox died; its message is above"; read -r ad lad <<<"$_seeded"
  if [ -z "$ad" ]; then skp "set-models.sh drops a removed role's blank ladder row only" "no .claude/agents + roles/orchestrator.md in the real tree"; teardown; return; fi
  [ -x "$SB_WORK/scripts/set-models.sh" ] || { cf "scripts/set-models.sh is absent or not executable"; finish "set-models.sh drops a removed role's blank ladder row only"; teardown; return; }
  [ -f "$ad/refactorer-worker.md" ] && grep -qE '^\| \*\*Refactorer' "$lad" || { skp "set-models.sh drops a removed role's blank ladder row only" "this tree ships no Refactorer pin or ladder row"; teardown; return; }
  local out rc after
  rm -f "$ad/refactorer-worker.md"
  cp "$lad" "$SB_TMP/lad.filled"
  _fill_ladder_row "$SB_TMP/lad.filled" Refactorer m-keep e-keep
  grep -qF '`m-keep`' "$SB_TMP/lad.filled" || _fixture_die "the test filler did not fill the Refactorer row"

  # (a) blank row.
  out="$( cd "$SB_WORK" && ./scripts/set-models.sh --all --model m-a --effort medium 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(a) --all exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  grep -qE '^\| \*\*Refactorer' "$lad" && cf "(a) the blank Refactorer row is still in the ladder"
  grep -E '^\| \*\*Dev' "$lad" | grep -F '`m-a`' >/dev/null || cf "(a) the Dev row was not written"
  printf '%s' "$out" | grep -i 'refactorer' | grep -i 'row' | grep -i 'removed' >/dev/null \
    || cf "(a) the output does not say the row was removed: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  cp "$lad" "$SB_TMP/lad.once"
  ( cd "$SB_WORK" && ./scripts/set-models.sh --all --model m-a --effort medium >/dev/null 2>&1 ); rc=$?
  [ "$rc" -eq 0 ] || cf "(a) the second --all exited $rc"
  cmp -s "$SB_TMP/lad.once" "$lad" || cf "(a) a second --all changed the ladder"

  # (b) filled row.
  cp "$SB_TMP/lad.filled" "$lad"
  out="$( cd "$SB_WORK" && ./scripts/set-models.sh --all --model m-b --effort xhigh 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(b) --all exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  after="$(grep -E '^\| \*\*Refactorer' "$lad")"
  [ "$after" = "$(grep -E '^\| \*\*Refactorer' "$SB_TMP/lad.filled")" ] || cf "(b) the filled Refactorer row was changed or removed: $after"
  printf '%s' "$out" | grep -i 'refactorer' | grep -i 'left' >/dev/null \
    || cf "(b) the output does not say the filled row was left: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"

  finish "set-models.sh --all deletes a removed role's ladder row while it is blank, writes the other rows, says so and is idempotent; a filled row stays and is reported"
  teardown
}

# =============================================================================
# CASE — set-models.sh AND kit-upgrade.sh's --help text names the surplus-positional case
#        under exit 1, apart from exit 2 (an unknown option) — the same distinction
#        finish-pr.sh's --help already spells out by name.
#
# Before this case, both scripts' only exit-status sentence was "a usage error exits 2, any
# other refusal 1" — a naive reader could not predict that a surplus positional (which LOOKS
# like a usage error) exits 1, not 2.
# =============================================================================
case_set_models_and_kit_upgrade_help_name_the_surplus_argument_exit() {
  cf_reset
  make_sandbox
  local sm="$SB_WORK/scripts/set-models.sh" ku="$SB_WORK/scripts/kit-upgrade.sh"
  [ -x "$sm" ] || cf "scripts/set-models.sh is absent or not executable — the kit ships it"
  [ -x "$ku" ] || cf "scripts/kit-upgrade.sh is absent or not executable — the kit ships it"

  # arm 1: --help text names the surplus-argument case under exit 1
  local help_sm help_ku
  help_sm="$( "$sm" --help 2>&1 )"
  help_ku="$( "$ku" --help 2>&1 )"
  printf '%s\n' "$help_sm" | grep -i 'surplus' >/dev/null \
    || cf "set-models.sh --help does not name a surplus/positional argument case at all: $(printf '%s' "$help_sm" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$help_ku" | grep -i 'surplus' >/dev/null \
    || cf "kit-upgrade.sh --help does not name a surplus/positional argument case at all: $(printf '%s' "$help_ku" | tr '\n' '|' | cut -c1-300)"

  # arm 2: the ACTUAL exit codes match what the help text now claims — a surplus positional is 1,
  # an unknown option is 2, for both scripts.
  local rc
  ( cd "$SB_WORK" && "$sm" surplus-positional >/dev/null 2>&1 ); rc=$?
  [ "$rc" -eq 1 ] || cf "set-models.sh with a surplus positional exited $rc, not 1"
  ( cd "$SB_WORK" && "$sm" --bogus-option >/dev/null 2>&1 ); rc=$?
  [ "$rc" -eq 2 ] || cf "set-models.sh with an unknown option exited $rc, not 2"

  ( cd "$SB_WORK" && "$ku" --into . surplus-positional >/dev/null 2>&1 ); rc=$?
  [ "$rc" -eq 1 ] || cf "kit-upgrade.sh with a surplus positional exited $rc, not 1"
  ( cd "$SB_WORK" && "$ku" --bogus-option >/dev/null 2>&1 ); rc=$?
  [ "$rc" -eq 2 ] || cf "kit-upgrade.sh with an unknown option exited $rc, not 2"

  finish "set-models.sh and kit-upgrade.sh --help each name the surplus-argument case under exit 1, apart from exit 2 (an unknown option), and the real exit codes match"
  teardown
}

# =============================================================================
# CASE — THE MODEL-SEAM FIXTURE DOES NOT INHERIT THE LIVE TREE'S MODEL STATE.
#
# A project that ran set-models.sh carries a filled ladder, other pins and other runner defaults.
# The cases that test the seam must start from the same sandbox on that tree as on a pristine one,
# or they test the tree's choices (and an adopter's own self-test turns red after the documented
# seam). This seeds a sandbox from the real tree, then from a copy of it that set-models.sh --all
# has been run over, and the two must be identical. THE EXPECTATION IS DERIVED FROM THE FIRST SEED,
# taken before the seam runs, never from the tree the second seed reads.
# =============================================================================
case_model_seam_fixtures_ignore_live_model_state() {
  cf_reset
  make_sandbox
  local ad lad
  local _seeded; _seeded="$(_seed_provisioning_sandbox)" || _fixture_die "_seed_provisioning_sandbox died; its message is above"; read -r ad lad <<<"$_seeded"
  if [ -z "$ad" ]; then skp "the model-seam fixture ignores the live tree's model state" "no .claude/agents + roles/orchestrator.md in the real tree"; teardown; return; fi
  local before="$SB_TMP/seed.before" used="$SB_TMP/used-tree" real_root="$REAL_REPO_ROOT" d out rc
  cp -R "$SB_WORK/.claude" "$before"; cp "$lad" "$SB_TMP/seed.ladder.before"

  # A copy of the real tree's harness directory, then the seam run over it the way an adopter runs it.
  mkdir -p "$used"
  for d in "$real_root/_claude" "$real_root/.claude"; do
    [ -d "$d/agents" ] && cp -R "$d" "$used/$(basename "$d")"
  done
  cp -R "$REAL_SCRIPTS" "$used/scripts"
  mkdir -p "$used/process" && cp "$real_root/process/MODELS.md" "$used/process/MODELS.md"
  out="$( cd "$used" && ./scripts/set-models.sh --all --model used-model --effort xhigh 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || _fixture_die "set-models.sh --all refused over the copy of the real tree: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  grep -rq 'used-model' "$used"/.claude "$used"/_claude 2>/dev/null && grep -q 'used-model' "$used/process/MODELS.md" \
    || _fixture_die "set-models.sh --all left no 'used-model' in the copy — the precondition this case needs did not take"

  # Seed again, from the used tree.
  rm -rf "$SB_WORK/.claude" "$SB_WORK/process/MODELS.md"
  REAL_REPO_ROOT="$used"
  local _seeded; _seeded="$(_seed_provisioning_sandbox)" || _fixture_die "_seed_provisioning_sandbox died; its message is above"; read -r ad lad <<<"$_seeded"
  REAL_REPO_ROOT="$real_root"
  local d2; d2="$(diff -r "$before" "$SB_WORK/.claude" 2>&1)"
  [ -z "$d2" ] \
    || cf "the seeded sandbox differs when the real tree ran set-models.sh --all: $(printf '%s' "$d2" | tr '\n' '|' | cut -c1-300)"
  grep -rq 'used-model' "$SB_WORK/.claude" "$lad" 2>/dev/null \
    && cf "the seeded sandbox carries the used tree's model into the fixture"
  d2="$(diff "$SB_TMP/seed.ladder.before" "$lad" 2>&1)"
  [ -z "$d2" ] || cf "the seeded ladder (process/MODELS.md) differs when the real tree ran set-models.sh --all: $(printf '%s' "$d2" | tr '\n' '|' | cut -c1-300)"

  finish "the model-seam fixture seeds the same sandbox from a tree that already ran set-models.sh --all as from one that did not"
  teardown
}

# =============================================================================
# CASE — `set-models.sh --list` IS READ-ONLY.
# =============================================================================
case_set_models_list_changes_nothing() {
  cf_reset
  make_sandbox
  local ad lad
  local _seeded; _seeded="$(_seed_provisioning_sandbox)" || _fixture_die "_seed_provisioning_sandbox died; its message is above"; read -r ad lad <<<"$_seeded"
  if [ -z "$ad" ]; then skp "set-models.sh --list changes nothing" "no .claude/agents + roles/orchestrator.md in the real tree"; teardown; return; fi
  local sm="$SB_WORK/scripts/set-models.sh"
  [ -x "$sm" ] || { cf "scripts/set-models.sh is absent or not executable — the kit ships it"; finish "set-models.sh --list changes nothing"; teardown; return; }

  local snapshot="$SB_TMP/claude.before3"
  cp -R "$SB_WORK/.claude" "$snapshot"; cp "$lad" "$SB_TMP/ladder.before3"

  local out rc
  out="$( cd "$SB_WORK" && ./scripts/set-models.sh --list 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "--list exited $rc, want 0: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  case "$out" in *dev*Dev*) : ;; *) cf "--list output does not appear to list the 'dev' class: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;; esac

  local d; d="$(diff -r "$snapshot" "$SB_WORK/.claude" 2>&1)"
  [ -z "$d" ] \
    || cf "--list changed a file under .claude/: $(printf '%s' "$d" | tr '\n' '|' | cut -c1-300)"
  cmp -s "$SB_TMP/ladder.before3" "$lad" || cf "--list changed process/MODELS.md"

  finish "set-models.sh --list exits 0, names the classes, and changes no file"
  teardown
}

# =============================================================================
# CASE — set-models.sh READS THE LADDER FROM process/MODELS.md, AND REFUSES A TREE WHERE THAT HOME IS MISSING OR THE
# ROWS ARE STILL IN THE ROLE DOC. The ladder is the project's own file, so an upgrade never replaces it; the role doc keeps
# the contract and its rider. Rows, each on a fresh copy of the seeded sandbox, each refusal exiting 1 with a Next:, one
# refusal= record and no file changed:
#   (missing)  no process/MODELS.md: --class and --list refuse as ladder-home-missing, naming the file;
#   (empty)    a process/MODELS.md with no ladder row: the same refusal;
#   (unmoved)  ladder rows in orchestrator.md § Model & effort contract beside a filled home: ladder-unmoved, naming both
#              files, so two tables never both stand; with no home as well, the Next: restores process/MODELS.md first;
#              (unmoved-spaced) the same for rows a table formatter spaced otherwise; both are in the drift report too;
#   (spaced)   a process/MODELS.md whose rows open `|**` or `|  **` is a ladder like any other: --class writes the row where it stands,
#              keeping its spacing, --list names the class as in the ladder and the drift report compares its cells;
#   (runners)  --runners reads no ladder, and writes the runners with the home missing.
# (missing), (empty) and (unmoved) fail on a set-models.sh that reads orchestrator.md's table, which writes in all three.
# =============================================================================
case_set_models_refuses_a_missing_or_unmoved_ladder_home() {
  cf_reset
  make_sandbox
  local L="set-models.sh refuses a missing or rowless process/MODELS.md as ladder-home-missing and ladder rows left in orchestrator.md, however spaced, as ladder-unmoved, each with a Next:, a record and no file changed; it writes a ladder row whose spacing a formatter set; --runners needs no ladder"
  local ad lad
  local _seeded; _seeded="$(_seed_provisioning_sandbox)" || _fixture_die "_seed_provisioning_sandbox died; its message is above"; read -r ad lad <<<"$_seeded"
  if [ -z "$ad" ]; then skp "$L" "no .claude/agents + roles/orchestrator.md in the real tree"; teardown; return; fi
  [ -x "$SB_WORK/scripts/set-models.sh" ] || { cf "scripts/set-models.sh is absent or not executable"; finish "$L"; teardown; return; }
  local orch="$SB_WORK/.claude/roles/orchestrator.md" base="$SB_TMP/sm-base" row out rc rule n
  grep -qE '^\| \*\*Dev' "$lad" || _fixture_die "case_set_models_refuses_a_missing_or_unmoved_ladder_home: the seeded process/MODELS.md has no Dev row"
  # The precondition, set rather than assumed: the role doc holds no ladder row (the table lives in process/MODELS.md).
  awk '/^## / { s = ($0 ~ /^## Model & effort contract/) } !(s && /^\| \*\*/) { print }' "$orch" > "$orch.new" && mv "$orch.new" "$orch"
  awk '/^## / { s = ($0 ~ /^## Model & effort contract/) } s && /^\| \*\*/ { f = 1 } END { exit !f }' "$orch" \
    && _fixture_die "case_set_models_refuses_a_missing_or_unmoved_ladder_home: the sandbox's orchestrator.md still holds ladder rows after they were removed"
  cp -R "$SB_WORK" "$base"
  # <row>;<rule>;<set-models arguments>
  while IFS=';' read -r row rule args; do
    [ -n "$row" ] || continue
    rm -rf "$SB_WORK" && cp -R "$base" "$SB_WORK"
    case "$row" in
      missing*) rm -f "$SB_WORK/process/MODELS.md" ;;
      empty)    awk '!/^\| \*\*/' "$base/process/MODELS.md" > "$SB_WORK/process/MODELS.md" ;;
      unmoved*) awk '{ print } /^## Model & effort contract/ { print ""; print "| Role / work class | Model | Effort |"; print "| --- | --- | --- |"; print "| **Dev** | `m-old` | `e-old` |" }' \
                  "$base/.claude/roles/orchestrator.md" > "$SB_WORK/.claude/roles/orchestrator.md"
                [ "$row" != unmoved-nohome ] || rm -f "$SB_WORK/process/MODELS.md"
                [ "$row" != unmoved-spaced ] || { sed 's/^| \*\*Dev\*\*/|**Dev**/' "$SB_WORK/.claude/roles/orchestrator.md" > "$orch.new" && mv "$orch.new" "$SB_WORK/.claude/roles/orchestrator.md"; } ;;
    esac
    cp -R "$SB_WORK" "$SB_TMP/sm-before"
    rm -rf "$SB_TMP/sm-rec"
    # shellcheck disable=SC2086
    out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/sm-rec" ./scripts/set-models.sh $args 2>&1 )"; rc=$?
    [ "$rc" -eq 1 ] || cf "($row) exited $rc, want 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
    printf '%s\n' "$out" | grep -F 'process/MODELS.md' >/dev/null || cf "($row) the refusal does not name process/MODELS.md: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
    case "$row" in unmoved*) printf '%s\n' "$( . "$SB_WORK/scripts/lib/model-pins.sh" && kit_model_blank_rows "$SB_WORK" )" | grep -F 'ladder rows still stand' >/dev/null || cf "($row) the drift report does not say that rows still stand in the role doc" ;; esac
    case "$row" in unmoved*) printf '%s\n' "$out" | grep -F 'orchestrator.md' >/dev/null || cf "($row) the refusal does not name orchestrator.md, where the rows still are: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)" ;; esac
    # With the home missing too, the route starts by restoring it: there is nowhere to move the rows to.
    [ "$row" != unmoved-nohome ] || printf '%s\n' "$out" | grep '^Next:' | grep -F 'restore process/MODELS.md' >/dev/null \
      || cf "($row) the Next: does not say to restore process/MODELS.md before moving the rows: $(printf '%s' "$out" | grep '^Next:' | cut -c1-240)"
    printf '%s\n' "$out" | grep '^Next:' >/dev/null || cf "($row) the refusal names no Next:: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
    n="$(cat "$SB_TMP/sm-rec"/*.tsv 2>/dev/null | grep -c "refusal=$rule" || true)"
    [ "${n:-0}" -eq 1 ] || cf "($row) $n record(s) carry refusal=$rule, want 1: $(cat "$SB_TMP/sm-rec"/*.tsv 2>/dev/null | tr '\n' '|' | cut -c1-240)"
    diff -r -x .git "$SB_TMP/sm-before" "$SB_WORK" >/dev/null 2>&1 \
      || cf "($row) the refused run changed the tree: $(diff -r -x .git "$SB_TMP/sm-before" "$SB_WORK" 2>&1 | head -4 | tr '\n' '|' | cut -c1-240)"
    rm -rf "$SB_TMP/sm-before"
  done <<'SM_HOME_ROWS'
missing;ladder-home-missing;--class dev --model m-x --effort high
missing-list;ladder-home-missing;--list
missing-all;ladder-home-missing;--all --model m-x --effort high
empty;ladder-home-missing;--class dev --model m-x --effort high
unmoved;ladder-unmoved;--class dev --model m-x --effort high
unmoved-nohome;ladder-unmoved;--class dev --model m-x --effort high
unmoved-spaced;ladder-unmoved;--class dev --model m-x --effort high
SM_HOME_ROWS
  # (spaced)
  rm -rf "$SB_WORK" && cp -R "$base" "$SB_WORK"
  sed -e 's/^| \*\*Dev/|**Dev/' -e 's/^| \*\*QA/|  **QA/' "$base/process/MODELS.md" > "$SB_WORK/process/MODELS.md"
  out="$( cd "$SB_WORK" && ./scripts/set-models.sh --class dev --model m-x --effort high 2>&1 && ./scripts/set-models.sh --class qa --model m-y --effort high 2>&1 )" \
    || cf "(spaced) --class refused a ladder over its rows' spacing: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  grep '^|\*\*Dev.*`m-x`.*`high`' "$SB_WORK/process/MODELS.md" >/dev/null && grep '^|  \*\*QA.*`m-y`.*`high`' "$SB_WORK/process/MODELS.md" >/dev/null \
    || cf "(spaced) the two rows were not written where they stand: $(grep -E '\*\*(Dev|QA)' "$SB_WORK/process/MODELS.md" | tr '\n' '|' | cut -c1-240)"
  ( cd "$SB_WORK" && ./scripts/set-models.sh --list 2>&1 ) | grep -E '^dev .*\(in the ladder\)' >/dev/null || cf "(spaced) --list does not name dev as in the ladder"
  out="$( . "$SB_WORK/scripts/lib/model-pins.sh"; kit_model_ladder_cell "$SB_WORK/process/MODELS.md" Dev model; kit_model_ladder_cell "$SB_WORK/process/MODELS.md" QA model )"
  [ "$out" = "m-x
m-y" ] || cf "(spaced) the drift report's reader finds '$(printf '%s' "$out" | tr '\n' ' ')' in the two rows, want m-x m-y"
  # (runners) the runner fallback is no ladder row: it is written with the home missing.
  rm -rf "$SB_WORK" && cp -R "$base" "$SB_WORK" && rm -f "$SB_WORK/process/MODELS.md"
  out="$( cd "$SB_WORK" && ./scripts/set-models.sh --runners --model m-r --effort high 2>&1 )"; rc=$?
  for n in wave-runner.js tranche-runner.js; do
    [ -f "$base/.claude/workflows/$n" ] || continue
    grep -q "'m-r'" "$SB_WORK/.claude/workflows/$n" || cf "(runners) --runners with no process/MODELS.md did not write m-r into $n: $(grep defaultModel "$SB_WORK/.claude/workflows/$n" | tr '\n' '|')"
  done
  [ "$rc" -eq 0 ] || cf "(runners) --runners with no process/MODELS.md exited $rc, want 0: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE AGENT-FACING PROSE THE KIT MOST DEPENDS ON IS READ BY SOMETHING.
#
# The role docs and `.claude/agents/` carry ruling-protected sentences that seats copy
# verbatim. PRESENCE, PER FILE: deletion is the defect, and a total hides a single file that
# lost the rider.
#
# WHAT THIS CANNOT DO (doctrine/negative-claims.md): it WILL NOT NOTICE A RIDER THAT IS
# PRESENT AND WRONG. It sees deletion and a new file that never carried the rule, not meaning.
# =============================================================================
case_agent_prose_carries_its_riders() {
  cf_reset
  make_sandbox
  local adir="$REAL_REPO_ROOT/.claude/agents" rdir="$REAL_REPO_ROOT/.claude/roles"
  local f base n=0 r

  # The riders are the seat rule's two declared tokens, the ones
  # case_provisioning_ceiling_keeps_the_seat_rule matches.
  local rider1='human-partnered' rider2='provisionable'

  if [ ! -d "$adir" ]; then
    skp "the agent-facing prose carries its riders" ".claude/agents/ is absent — this project ships no leaf-worker definitions"
    teardown; return
  fi

  for f in "$adir"/*.md; do
    [ -f "$f" ] || continue
    base="$(basename "$f")"; n=$(( n + 1 ))
    for r in "$rider1" "$rider2"; do
      grep -qF "$r" "$f" \
        || cf "$base carries no '$r' — every other leaf-worker definition states the provisioning rider, and a definition that lost it tells its worker nothing about the ceiling it must not exceed"
    done
    # A leaf worker says it is one. The tools list is the mechanism; the sentence is what
    # the agent reads, and only the sentence travels into a hand-written definition.
    grep -qiE 'leaf worker|do not spawn' "$f" \
      || cf "$base does not say it is a leaf worker — the absent Agent/Workflow tools are the mechanism, and the sentence is the only half a hand-written sibling would copy"
  done

  # ── INSTRUMENT CHECK: a loop over an empty directory reports full coverage.
  [ "$n" -ge 5 ] \
    || cf "only $n leaf-worker definition(s) were read — expected at least 5. The glob stopped matching, so 'every one carries the rider' is true of almost nothing"

  # THE ROLE DOCS, same rider, same reason — and this is the half that had NO reader at all.
  local rn=0
  if [ -d "$rdir" ]; then
    for f in "$rdir"/*.md; do
      [ -f "$f" ] || continue
      base="$(basename "$f")"; rn=$(( rn + 1 ))
      grep -qF "$rider1" "$f" \
        || cf "role doc $base carries no '$rider1' — the seat-vs-worker distinction is what stops a role being provisioned like a leaf, and it is stated nowhere else in the file"
    done
    [ "$rn" -ge 4 ] \
      || cf "only $rn role doc(s) were read — expected at least 4"
  fi

  finish "every one of the $n leaf-worker definitions and $rn role docs carries the provisioning rider, per FILE rather than in total — a total hides the silent singular fall. NOT COVERED: a rider that is present and WRONG; this reads for deletion, not for meaning"
  teardown
}
