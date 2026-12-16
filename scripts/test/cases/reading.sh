# KIT-CLASS: MIXED — self-test harness, the reading load. See process/EXTRACTION.md.
# =============================================================================
# scripts/test/cases/reading.sh — sourced by scripts/test/run.sh, never run on its own.
#
# THE READING SET IS DERIVED FROM THE KIT'S OWN TEXT AND HELD UNDER A BAR. process/READING.tsv
# lists, per leg, what a session reads before its first edit; this file derives the same set from
# the text and compares. The functions below are pure (root in, text out), so
# another tool may source this file and sum the legs with them.
#
# A LEG is one way a session starts: dev-dispatched, qa-dispatched, orchestrator, pm, day-one, and
# the floor every post-day-one session shares. A leg's sum is its `read` rows; `on-demand` rows are
# not counted. Bytes are the unit; tokens are printed as bytes/4 and are an estimate.
#
# WHAT IT DERIVES, per leg (_rd_roots is the one place the anchors live):
#   roots     files the leg starts from: the agent file, the runner prompt, the adapter template, the stub.
#   forced    the .md paths a read line names: a root's `## Read order`, the runner's read line, the
#             adapter's opening paragraphs and `## Session start`, the stub's two read sections. Each file
#             reached that way is read the same way (its own `## Read order`), until nothing is added.
#             `AGENTS.md` is the floor and is not followed.
#   candidates every `skills/<name>/` link in a root or a file it reaches, except process/MANUAL.md,
#             which names every skill because naming them is its job.
# WHAT IT CHECKS:
#   K1  a forced path has no row in the leg
#   K2  a row's file is neither a root nor reached by the leg
#   K3  a candidate has no row, or an on-demand row has no trigger
#   K4  a row does not resolve (its file, its heading, its anchor, its quote), carries a class that is not
#       read or on-demand, or a leg has no bar. A `read` row that is not a root carries a verbatim quote of
#       the text that mandates it, so rewording that text reddens the row.
#   K5  a leg's `read` bytes exceed its bar
# A SECTION is: empty (the whole file); `## X` or `### X` (the heading to the next one of the same or a
# higher level, fenced code ignored); @nocomment (the file without its HTML comments); @descriptions (the
# `description:` line of every skill); @devPrompt, @qaPrompt (wave-runner.js: the COMMON block, each template
# const that function names, and the function); @lines:<start>||<end> (from the first line starting <start> to the first later line starting <end>).
# THE BOARD REPORT IS NOT A ROW: it is a run's output, not a file.
# =============================================================================

_RD_LEGS="dev-dispatched qa-dispatched orchestrator pm day-one floor"
_RD_SEP="$(printf '\037')"   # fields are held with US so an empty field survives `read`
_RD_ADAPTER='process/templates/AGENTS-adapter.template.md'
# The one phrase that un-mandates a read: the C1 wording. An on-demand row of a forced path must quote it, so a reclass needs the text itself rewritten.
_RD_UNMANDATE='read the section a step cites'
# Paths the adapter and the stub name without telling a session to read them (a module hint, a rule cite, a log it writes to, the template SEED builds from):
# an on-demand row of one needs only a quote of the text that names it, while the line that names it holds no "read" (_rd_cite_clean).
_RD_CITED='process/contracts/role-gate.md progress.md'

# _rd_started <root> — day one has begun: kit-init has stamped scripts/config.sh, or AGENTS.md no longer carries the
# scaffolding sentinel. From then on the project fills its PROJECT.md and adapter, so the kit's reading set is not what it reads.
_rd_started() { grep -qF "$KIT_STAMP_MARK" "$1/scripts/config.sh" 2>/dev/null || ! grep -qxF "$KIT_SCAFFOLD_MARK" "$1/AGENTS.md" 2>/dev/null; }

# _rd_roots <leg> — the anchors, one per line, tab separated:
#   scan <file> <section>              counted; its text is scanned for candidates and held for quotes
#   range <file> <start ERE> <end ERE> a read range: the .md paths in it are forced
#   line <file> <section> <ERE>        the lines of that text matching ERE: bare words ending .md are forced
_rd_roots() {
  local sk='.claude/skills/*/SKILL.md' ad="$_RD_ADAPTER" rw='.claude/workflows/wave-runner.js'
  _rd_adapter_roots() {
    printf 'scan\t%s\t@nocomment\n' "$ad"
    printf 'scan\t%s\t@descriptions\n' "$sk"
    printf 'range\t%s\t^# AGENTS\\.md\t^## \n' "$ad"
    printf 'range\t%s\t^## Session start\t^## \n' "$ad"
  }
  case "$1" in
    dev-dispatched)
      printf 'scan\t.claude/agents/dev-worker.md\t\n'
      printf 'range\t.claude/agents/dev-worker.md\t^## Read order\t^## \n'
      printf 'scan\t%s\t@devPrompt\n' "$rw"
      printf 'line\t%s\t@devPrompt\t^- Read AGENTS\\.md first\n' "$rw"
      _rd_adapter_roots ;;
    qa-dispatched)
      printf 'scan\t.claude/agents/qa-worker.md\t\n'
      printf 'range\t.claude/agents/qa-worker.md\t^## Read order\t^## \n'
      printf 'scan\t%s\t@qaPrompt\n' "$rw"
      printf 'line\t%s\t@qaPrompt\t^- Read AGENTS\\.md first\n' "$rw"
      _rd_adapter_roots ;;
    orchestrator)
      printf 'scan\t.claude/skills/orchestrate/SKILL.md\t\n'
      printf 'range\t.claude/skills/orchestrate/SKILL.md\t^1\\. \\*\\*Read order\t^2\\. \n'
      _rd_adapter_roots ;;
    pm)
      printf 'scan\t.claude/roles/pm.md\t\n'
      _rd_adapter_roots ;;
    day-one)
      printf 'scan\tAGENTS.md\t\n'
      printf 'range\tAGENTS.md\t^## Your one job\t^## \n'
      printf 'range\tAGENTS.md\t^## What already binds you\t^## \n'
      printf 'scan\t.claude/skills/start/SKILL.md\t\n'
      printf 'scan\t%s\t@descriptions\n' "$sk" ;;
    floor) _rd_adapter_roots ;;
  esac
  unset -f _rd_adapter_roots
}

# _rd_text <root> <file> <section> — the text a row counts, on stdout; status 1 when it does not resolve.
_rd_text() {
  local root="$1" f="$2" s="$3" p r a b out
  if [ "$s" = "@descriptions" ]; then
    for p in "$root"/.claude/skills/*/SKILL.md; do
      [ -f "$p" ] || return 1
      awk '/^---[ \t]*$/ { b++; next } b == 1 && /^description:/ { print; exit }' "$p"
    done
    return 0
  fi
  [ -f "$root/$f" ] || return 1
  case "$s" in
    '') cat "$root/$f" ;;
    @nocomment)
      awk '{ line = $0; out = ""; hit = 0
        while (1) {
          if (inc) { i = index(line, "-->"); if (!i) { line = ""; break } line = substr(line, i + 3); inc = 0 }
          i = index(line, "<!--"); if (!i) break
          out = out substr(line, 1, i - 1); line = substr(line, i + 4); inc = 1; hit = 1
        }
        out = out line
        if (!hit || out ~ /[^ \t]/) print out }' "$root/$f" ;;
    @devPrompt|@qaPrompt)
      out="$(awk -v fn="${s#@}" '
        tn == "" && match($0, /^const [A-Z_]+ = `/) { tn = substr($0, 7, RLENGTH - 10); tpl[tn] = $0; next }
        tn != "" { tpl[tn] = tpl[tn] "\n" $0; if ($0 ~ /^`[ \t]*$/) { order[++n] = tn; tn = "" } next }
        st == 0 && index($0, "function " fn "(") == 1 { st = 1; body = $0; next }
        st == 1 { body = body "\n" $0; if ($0 ~ /^}[ \t]*$/) st = 2; next }
        END { if (st != 2 || !("COMMON" in tpl)) exit 1
          print tpl["COMMON"]
          for (i = 1; i <= n; i++) if (order[i] != "COMMON" && body ~ ("(^|[^A-Za-z0-9_])" order[i] "([^A-Za-z0-9_]|$)")) print tpl[order[i]]
          print body }' "$root/$f")" || return 1
      printf '%s\n' "$out" ;;
    @lines:*)
      r="${s#@lines:}"; a="${r%%||*}"; b="${r#*||}"
      out="$(RD_A="$a" RD_B="$b" awk '
        BEGIN { a = ENVIRON["RD_A"]; b = ENVIRON["RD_B"] }
        st == 0 && index($0, a) == 1 { st = 1 }
        st == 1 && NR > 0 && started && index($0, b) == 1 { st = 2 }
        st == 1 { print; started = 1 }
        END { exit (st == 2 ? 0 : 1) }' "$root/$f")" || return 1
      printf '%s\n' "$out" ;;
    '#'*)
      out="$(RD_H="$s" awk '
        BEGIN { h = ENVIRON["RD_H"]; n = 0; while (substr(h, n + 1, 1) == "#") n++ }
        /^```/ { fence = !fence; if (st == 1) print; next }
        fence { if (st == 1) print; next }
        st == 0 { if (index($0, h) == 1) { st = 1; print } ; next }
        st == 1 { if (match($0, /^#+ /) && RLENGTH - 1 <= n) { st = 2; exit } print }
        END { exit (st >= 1 ? 0 : 1) }' "$root/$f")" || return 1
      printf '%s\n' "$out" ;;
    *) return 1 ;;
  esac
}

# _rd_bytes <root> <file> <section> — the bytes a row counts, 0 for one that does not resolve.
_rd_bytes() { _rd_text "$@" 2>/dev/null | wc -c | tr -d ' '; }

# _rd_range <root> <file> <start ERE> <end ERE> — the lines from the first start match to the next end match.
_rd_range() {
  RD_S="$3" RD_E="$4" awk '
    BEGIN { s = ENVIRON["RD_S"]; e = ENVIRON["RD_E"] }
    st == 0 && $0 ~ s { st = 1; print; next }
    st == 1 { if (e != "" && $0 ~ e) exit; print }' "$1/$2"
}

# _rd_norm <dir> <token> — the root-relative path a token names; a ../ climbs from <dir>.
_rd_norm() {
  awk -v d="$1" -v t="$2" 'BEGIN {
    sub(/^\.\//, "", t)
    full = (t ~ /^\.\.\// && d != "") ? d "/" t : t
    n = split(full, a, "/"); m = 0
    for (i = 1; i <= n; i++) { if (a[i] == "" || a[i] == ".") continue; if (a[i] == "..") { if (m > 0) m--; continue } b[++m] = a[i] }
    s = ""; for (i = 1; i <= m; i++) s = s (i > 1 ? "/" : "") b[i]
    print s }'
}

# _rd_paths <root> <file> <bare> — stdin is text of <file>; the existing .md paths it names: backticked, a link
# target, and with <bare> 1 every word. AGENTS.md is the floor and is not followed.
_rd_paths() {
  local tok p d
  case "$2" in */*) d="${2%/*}" ;; *) d="" ;; esac
  awk -v bare="$3" '
    function emit(x) { sub(/#.*/, "", x); if (x ~ /^[A-Za-z0-9_.\/-]+\.md$/) print x }
    { t = $0
      while (match(t, /`[^`]+`/)) { emit(substr(t, RSTART + 1, RLENGTH - 2)); t = substr(t, RSTART + RLENGTH) }
      t = $0
      while (match(t, /\]\([^) ]+/)) { emit(substr(t, RSTART + 2, RLENGTH - 2)); t = substr(t, RSTART + RLENGTH) }
      if (bare == 1) { n = split($0, w, /[^A-Za-z0-9_.\/-]+/); for (i = 1; i <= n; i++) emit(w[i]) } }' |
  while IFS= read -r tok; do
    p="$(_rd_norm "$d" "$tok")"
    [ "$p" = "AGENTS.md" ] && continue
    [ -f "$1/$p" ] && printf '%s\n' "$p"
  done | awk '!seen[$0]++'
}

# _rd_skills <root> — stdin is text; the SKILL.md of every skills/<name>/ it links, that exists.
_rd_skills() {
  local s
  awk '{ t = $0; while (match(t, /skills\/[a-z0-9-]+\//)) { print substr(t, RSTART + 7, RLENGTH - 8); t = substr(t, RSTART + RLENGTH) } }' |
  awk '!seen[$0]++' |
  while IFS= read -r s; do
    [ -f "$1/.claude/skills/$s/SKILL.md" ] && printf '.claude/skills/%s/SKILL.md\n' "$s"
  done
}

# _rd_note_forced <root> <file> <bare> <dir> [<also>] — stdin is a text that forces reads: the .md paths it names join
# <dir>/forced (and <also>), each with the whole text, folded to one line, in <dir>/forcetext.
_rd_note_forced() {
  local p folded
  cat > "$4/force.txt"
  folded="$(tr '\n' ' ' < "$4/force.txt" | tr -s ' ')"
  _rd_paths "$1" "$2" "$3" < "$4/force.txt" > "$4/force.paths"
  while IFS= read -r p; do
    [ -n "$p" ] || continue
    printf '%s\n' "$p" >> "$4/forced"
    [ -z "${5:-}" ] || printf '%s\n' "$p" >> "$5"
    printf '%s%s%s\n' "$p" "$_RD_SEP" "$folded" >> "$4/forcetext"
    printf '%s%s%s\n' "$p" "$_RD_SEP" "$(grep -F -- "$p" "$4/force.txt" | tr '\n' ' ')" >> "$4/forceline"
  done < "$4/force.paths"
}

# _rd_reach <root> <leg> <dir> — derive the leg's sets into <dir>: roots, forced (and forcetext), cands, pool (every text read).
_rd_reach() {
  local root="$1" leg="$2" d="$3" kind f a b p
  : > "$d/roots"; : > "$d/forced"; : > "$d/forcetext"; : > "$d/forceline"; : > "$d/cands"; : > "$d/pool"; : > "$d/closure"; : > "$d/unresolved"
  while IFS="$_RD_SEP" read -r kind f a b; do
    [ -n "$kind" ] || continue
    case "$kind" in
      scan)
        printf '%s%s%s\n' "$f" "$_RD_SEP" "$a" >> "$d/roots"
        if _rd_text "$root" "$f" "$a" > "$d/text" 2>/dev/null; then
          cat "$d/text" >> "$d/pool"
          _rd_skills "$root" < "$d/text" >> "$d/cands"
        else printf 'root %s %s\n' "$f" "$a" >> "$d/unresolved"; fi ;;
      range)
        if [ -f "$root/$f" ]; then _rd_range "$root" "$f" "$a" "$b" | _rd_note_forced "$root" "$f" 0 "$d"
        else printf 'root %s\n' "$f" >> "$d/unresolved"; fi ;;
      line)
        if _rd_text "$root" "$f" "$a" > "$d/text" 2>/dev/null; then
          RD_L="$b" awk '$0 ~ ENVIRON["RD_L"]' "$d/text" | _rd_note_forced "$root" "$f" 1 "$d"
        else printf 'root %s %s\n' "$f" "$a" >> "$d/unresolved"; fi ;;
    esac
  done <<RD_ROOTS_EOF
$(_rd_roots "$leg" | tr '\t' '\037')
RD_ROOTS_EOF
  # Each file a read line reaches is read the same way: its own `## Read order`, until nothing is added.
  awk '!seen[$0]++' "$d/forced" > "$d/todo"
  while [ -s "$d/todo" ]; do
    : > "$d/next"
    while IFS= read -r p; do
      grep -qxF "$p" "$d/closure" && continue
      printf '%s\n' "$p" >> "$d/closure"
      cat "$root/$p" >> "$d/pool"
      [ "$p" = "process/MANUAL.md" ] || _rd_skills "$root" < "$root/$p" >> "$d/cands"
      _rd_range "$root" "$p" '^## Read order' '^## ' | _rd_note_forced "$root" "$p" 0 "$d" "$d/next"
    done < "$d/todo"
    awk '!seen[$0]++' "$d/next" > "$d/todo"
  done
  awk '!seen[$0]++' "$d/forced" > "$d/f.u"; mv "$d/f.u" "$d/forced"
  awk '!seen[$0]++' "$d/cands" > "$d/c.u"; mv "$d/c.u" "$d/cands"
}

# _rd_has_row <rows> <leg> <file> — the leg has a row for the file.
_rd_has_row() { awk -F"$_RD_SEP" -v l="$2" -v f="$3" '$1 == l && $3 == f { found = 1 } END { exit !found }' "$1"; }

# _rd_in_pool <pool> <quote> — the quote is in the text, whitespace folded.
_rd_in_pool() {
  RD_Q="$2" awk '
    BEGIN { RS = "\037"; q = ENVIRON["RD_Q"]; gsub(/[ \t\n]+/, " ", q) }
    { gsub(/[ \t\n]+/, " "); if (index($0, q)) found = 1 }
    END { exit !found }' "$1"
}

# _rd_in_force <forcetext> <path> <quote> — the quote is in a text that forces <path>.
_rd_in_force() {
  RD_P="$2" RD_Q="$3" awk -F"$_RD_SEP" '
    BEGIN { q = ENVIRON["RD_Q"]; gsub(/[ \t\n]+/, " ", q) }
    $1 == ENVIRON["RD_P"] && index($2, q) { found = 1 }
    END { exit !found }' "$1"
}

# _rd_unmandates <quote> — the quote holds the one un-mandating phrase, in any case.
_rd_unmandates() { RD_Q="$1" RD_M="$_RD_UNMANDATE" awk 'BEGIN { exit !index(tolower(ENVIRON["RD_Q"]), tolower(ENVIRON["RD_M"])) }'; }

# _rd_cite_clean <forceline> <path> — the lines that name <path> hold no mandating "read" (a whole word, any case) once the
# un-mandating phrase is taken out.
_rd_cite_clean() {
  RD_P="$2" RD_M="$_RD_UNMANDATE" awk -F"$_RD_SEP" '
    $1 == ENVIRON["RD_P"] { t = tolower($2); m = tolower(ENVIRON["RD_M"])
      while ((i = index(t, m)) > 0) t = substr(t, 1, i - 1) " " substr(t, i + length(m))
      gsub(/[^a-z]+/, " ", t); n = split(t, w, " ")
      for (j = 1; j <= n; j++) if (w[j] == "read") bad = 1 }
    END { exit bad }' "$1"
}

# _rd_force_ok <rows> <leg> <path> <forcetext> <forceline> — a forced path is covered when the leg holds a `read` row for the whole
# file, or an `on-demand` one for the whole file whose quote is in the text that forces it: the text itself says it is not read.
_rd_force_ok() {
  local cls q ok
  case " $_RD_CITED " in *" $3 "*) ok=1 ;; *) ok=0 ;; esac
  [ "$ok" = 0 ] || _rd_cite_clean "$5" "$3" || ok=0
  while IFS="$_RD_SEP" read -r cls q; do
    [ "$cls" = read ] && return 0
    [ "$cls" = on-demand ] && [ -n "$q" ] && _rd_in_force "$4" "$3" "$q" && { [ "$ok" = 1 ] || _rd_unmandates "$q"; } && return 0
  done <<RD_FORCE_EOF
$(awk -F"$_RD_SEP" -v l="$2" -v f="$3" '$1 == l && $3 == f && $4 == "" { print $5 FS $7 }' "$1")
RD_FORCE_EOF
  return 1
}

# _rd_check <root> — findings, one `K<n> <leg>: <what>` line each; then per leg `SUM <leg> <bytes> <bar>`, and a
# `RAISE <leg> <bar_base> <bar_bytes> <percent of base> <why>` line for each bar above its base.
_rd_check() {
  local root="$1" tsv="${RD_TSV:-$1/process/READING.tsv}" tmp leg d rows n bytes bar sum p own top
  local rleg role file section class trigger quote cbar cbase why barf base
  [ -f "$tsv" ] || { echo "K4 -: $tsv is absent, so no leg has a reading set"; return 0; }
  tmp="$(mktemp -d)" || return 1
  rows="$tmp/rows"
  awk -F'\t' '/^#/ || /^[ \t]*$/ { next } NF != 10 { printf "K4 -: a row of the table has %d fields, not 10: %s\n", NF, $3 > "/dev/stderr" } { print }' "$tsv" 2>"$tmp/shape" | tr '\t' '\037' > "$rows"
  cat "$tmp/shape"
  for leg in $_RD_LEGS; do
    d="$tmp/$leg"; mkdir -p "$d"
    n="$(awk -F"$_RD_SEP" -v l="$leg" '$1 == l { n++ } END { print n + 0 }' "$rows")"
    [ "$n" -gt 0 ] || { echo "K4 $leg: the table has no row for this leg"; continue; }
    _rd_reach "$root" "$leg" "$d"
    while IFS= read -r p; do echo "K4 $leg: the anchor $p does not resolve in this tree"; done < "$d/unresolved"
    while IFS= read -r p; do
      [ -n "$p" ] || continue
      _rd_force_ok "$rows" "$leg" "$p" "$d/forcetext" "$d/forceline" \
        || echo "K1 $leg: $p is named by a read line and has no read row for the whole file, nor an on-demand row whose quote is in the text that names it and holds 'read the section a step cites'. Next: add the row to process/READING.tsv, or reword the text that names it."
    done < "$d/forced"
    while IFS= read -r p; do
      [ -n "$p" ] || continue
      _rd_has_row "$rows" "$leg" "$p" || echo "K3 $leg: $p is linked by the text this leg reads and has no row. Next: add a read or on-demand row for it to process/READING.tsv."
    done < "$d/cands"
    sum=0; barf=0; bar=""; base=""; : > "$d/sizes"
    while IFS="$_RD_SEP" read -r rleg role file section class trigger quote cbar cbase why; do
      [ "$rleg" = "$leg" ] || continue
      case "$class" in read|on-demand) ;; *) echo "K4 $leg: $file has class '$class', which is neither read nor on-demand" ;; esac
      own=0
      grep -qxF "$file$_RD_SEP$section" "$d/roots" && own=1
      if [ "$own" = 0 ] && ! grep -qxF "$file" "$d/forced" && ! grep -qxF "$file" "$d/cands"; then
        echo "K2 $leg: the row for $file is not reached by anything this leg reads"
      fi
      if [ "$class" = "on-demand" ] && [ -z "$trigger" ]; then
        echo "K3 $leg: the on-demand row for $file '$section' has no trigger"
      fi
      if ! _rd_text "$root" "$file" "$section" > "$tmp/row" 2>/dev/null; then
        echo "K4 $leg: the row for $file '$section' does not resolve"
        continue
      fi
      if [ -n "$quote" ]; then
        # a whole-file row of a forced path is held to the text that forces it; any other row to the text the leg reads
        if [ -z "$section" ] && grep -qxF "$file" "$d/forced"; then
          _rd_in_force "$d/forcetext" "$file" "$quote" \
            || echo "K4 $leg: the quote for $file is not in the text that names it: $quote. Next: the text changed; set the row's class and quote in process/READING.tsv to what the leg now reads."
        else
          _rd_in_pool "$d/pool" "$quote" \
            || echo "K4 $leg: the quote for $file '$section' is in no text this leg reads: $quote. Next: the text changed; set the row's class and quote in process/READING.tsv to what the leg now reads."
        fi
      elif [ "$class" = "read" ] && [ "$own" = 0 ]; then
        echo "K4 $leg: the read row for $file '$section' has no quote of the text that mandates it"
      fi
      if [ "$class" = "read" ]; then
        bytes="$(wc -c < "$tmp/row" | tr -d ' ')"
        sum=$(( sum + bytes ))
        printf '%s %s %s\n' "$bytes" "$file" "$section" >> "$d/sizes"
      fi
      if [ -n "$cbar" ]; then
        barf=$(( barf + 1 )); bar="$cbar"; base="$cbase"
        if [ -z "$cbase" ]; then echo "K4 $leg: the root row has a bar_bytes and no bar_base"
        elif [ "$cbar" -gt "$cbase" ]; then
          if [ -z "$why" ]; then
            echo "K6 $leg: bar_bytes $cbar is above bar_base $cbase and the why is empty. Next: say why in the row's why column, or set bar_bytes back to the sum."
          else
            echo "RAISE $leg $cbase $cbar $(awk -v a="$cbar" -v b="$cbase" 'BEGIN { printf "%.1f%%", (a - b) * 100 / b }') $why"
          fi
        fi
      fi
    done < "$rows"
    [ "$barf" -eq 1 ] || echo "K4 $leg: the leg carries $barf bars, not one"
    if [ "$barf" -eq 1 ] && [ "$sum" -gt "$bar" ]; then
      top="$(sort -rn "$d/sizes" | awk 'NR <= 3 { printf "%s%s (%d B)", sep, $2 ($3 != "" ? " " $3 : ""), $1; sep = ", " }')"
      echo "K5 $leg: reads $sum bytes, above its bar of $bar. Largest rows: $top. Table: process/READING.tsv. Next: shrink what the leg reads, or raise bar_bytes in the table with a why; then re-measure with ./scripts/test/run.sh --cases case_reading_set_is_derived_and_under_its_bar."
    fi
    echo "SUM $leg $sum ${bar:--}"
  done
  rm -rf "$tmp"
}

# _rd_fixture <name> <root> <into> — a copy of <root> with one fault planted, for the fixtures below.
_rd_fixture() {
  local n="$1" src="$2" dst="$3" f t="$3/process/READING.tsv"
  rm -rf "$dst"; mkdir -p "$dst"
  ( cd "$src" && tar cf - . ) | ( cd "$dst" && tar xf - ) || return 1
  case "$n" in
    # F1: a path joins the dev worker's read order, and the table does not show it
    F1) f="$dst/.claude/agents/dev-worker.md"
        awk '/^## You are a leaf worker/ { print "`process/doctrine/rigor-tiers.md`"; print "" } { print }' "$f" > "$f.n" && mv "$f.n" "$f" ;;
    # F2: a row for a file no read line names
    F2) printf 'dev-dispatched\tDev\tprocess/doctrine/rigor-tiers.md\t\tread\t\tthe quote\t\t\t\n' >> "$t" ;;
    # F3: a skill the dev role doc links and the table does not class
    F3) printf '\n4b. **Plan.** Invoke [product-brainstorming](../skills/product-brainstorming/)\n' >> "$dst/.claude/roles/dev.md" ;;
    # F4: bytes in a section row (the adapter without its comments)
    F4) printf '%04000d\n' 0 >> "$dst/$_RD_ADAPTER" ;;
    # F5: bytes in the dev prompt
    F5) f="$dst/.claude/workflows/wave-runner.js"
        awk '/^function devPrompt/ { inside = 1 } inside && /^Return the structured result only/ { printf "- %4000s\n", "x"; inside = 0 } { print }' "$f" > "$f.n" && mv "$f.n" "$f" ;;
    # F15: bytes in a template the QA prompt's function sends (the worktree mode), outside COMMON and the function
    F15) f="$dst/.claude/workflows/wave-runner.js"
         awk '/^const WORKTREE_MODE = `/ { inside = 1 } inside && /^`[ \t]*$/ { printf "- %4000s\n", "x"; inside = 0 } { print }' "$f" > "$f.n" && mv "$f.n" "$f" ;;
    # F6: a heading a row names is renamed
    F6) f="$dst/process/MANUAL.md"
        sed 's/^### The leg-report contract/### The leg report contract/' "$f" > "$f.n" && mv "$f.n" "$f" ;;
    # F7: an adopted project: the stub is gone and an adapter stands in its place
    F7) printf '# AGENTS.md — a project that finished day one\n' > "$dst/AGENTS.md" ;;
    # F16: kit-init has stamped the configuration seam, so day one has begun and the adopter is filling PROJECT.md
    F16) printf '\n%s on 2026-01-01 — prefix XYZ, trunk main.\n' "$KIT_STAMP_MARK" >> "$dst/scripts/config.sh" ;;
    # F8: a mandated file is reclassed on-demand, which takes it out of the sum
    F8) awk -F'\t' -v OFS='\t' '$1 == "dev-dispatched" && $3 == ".claude/roles/dev.md" && $4 == "" { $5 = "on-demand"; $6 = "the table says so"; $7 = "" } { print }' "$t" > "$t.n" && mv "$t.n" "$t" ;;
    # F9: the whole-file read row of a mandated file is swapped for a row of one section
    F9) awk -F'\t' -v OFS='\t' '$1 == "dev-dispatched" && $3 == ".claude/roles/dev.md" && $4 == "" { $4 = "## Handoff to QA" } { print }' "$t" > "$t.n" && mv "$t.n" "$t" ;;
    # F10: a bar raised above its base with no why
    F10) awk -F'\t' -v OFS='\t' '$1 == "dev-dispatched" && $8 != "" { $8 = $9 + 1000; $10 = "" } { print }' "$t" > "$t.n" && mv "$t.n" "$t" ;;
    # F13: a cited path gets a mandate on the line that names it
    F13) f="$dst/$_RD_ADAPTER"
         sed 's|^\*\*Optional modules ship off\.\*\* |&Read `process/MODULES.md` first. |' "$f" > "$f.n" && mv "$f.n" "$f" ;;
    # F14: the one line that cites the role gate stops saying 'Rule:' and says 'Read:' (a mandate on the cited line)
    F14) f="$dst/$_RD_ADAPTER"
         sed 's|Rule: \[`process/contracts/role-gate.md`\]|Read: [`process/contracts/role-gate.md`]|' "$f" > "$f.n" && mv "$f.n" "$f" ;;
    # F12: the same reclass with the mandating sentence kept as the quote
    F12) awk -F'\t' -v OFS='\t' '$1 == "dev-dispatched" && $3 == ".claude/roles/dev.md" && $4 == "" { $5 = "on-demand"; $6 = "the table says so" } { print }' "$t" > "$t.n" && mv "$t.n" "$t" ;;
    # F11: the same raise with a why, which is allowed and printed
    F11) awk -F'\t' -v OFS='\t' '$1 == "dev-dispatched" && $8 != "" { $8 = $9 + 1000; $10 = "a plain reason" } { print }' "$t" > "$t.n" && mv "$t.n" "$t" ;;
  esac
}

# =============================================================================
# CASE — THE READING SET IS DERIVED FROM THE TEXT AND HELD UNDER ITS BAR.
#
# process/READING.tsv is a projection of the kit's own read lines plus a bar per leg, held to them by
# derivation (the header above). The bar is a ratchet: bar_base is the bar at the last cut, a lane may raise
# bar_bytes above it with a why in the same commit, and the case prints each raise as a percentage of the base
# without gating on its size. Each fixture plants one fault in a scratch copy and must be caught by the check built
# for it; a fixture that is not caught means the check no longer sees it.
# N/A once day one has begun: the project fills its adapter and its PROJECT.md from then on.
# =============================================================================
case_reading_set_is_derived_and_under_its_bar() {
  cf_reset
  local L="the reading set is derived from the kit's text and every leg is within its bar" base fx out n
  if _rd_started "$REAL_REPO_ROOT"; then
    skp_lived "$L" "day one has begun here (kit-init stamped scripts/config.sh, or AGENTS.md is no longer the stub), so process/READING.tsv does not describe what this project reads"
    return
  fi
  base="$(mktemp -d)"; _scratch_register "$base"; fx="$(mktemp -d)"; _scratch_register "$fx"
  ( cd "$REAL_REPO_ROOT" && tar cf - --exclude=./.git --exclude=./packs . ) | ( cd "$base" && tar xf - ) \
    || { cf "(instrument) the tree could not be copied for the fixtures"; rm -rf "$base" "$fx"; finish "$L"; return; }

  # The real tree: no finding, and every leg answered.
  out="$(_rd_check "$base")"
  n="$(printf '%s\n' "$out" | awk '/^SUM / { n++ } END { print n + 0 }')"
  [ "$n" -eq "$(printf '%s\n' $_RD_LEGS | awk 'END { print NR }')" ] \
    || cf "(instrument) the check answered for $n leg(s), not for each of: $_RD_LEGS"
  printf '%s\n' "$out" | awk '/^SUM / { printf "  reading: %-15s %7d B (~%d tokens)  bar %s B\n", $2, $3, int($3 / 4 + 0.5), $4
    if ($4 != "-" && $3 < $4) printf "  reading note: %s: the bar exceeds the sum by %d B; lower it\n", $2, $4 - $3 }'
  printf '%s\n' "$out" | awk '/^RAISE / { w = $6; for (i = 7; i <= NF; i++) w = w " " $i; printf "  reading raise: %s bar_bytes %d is %s above bar_base %d: %s\n", $2, $4, $5, $3, w }'
  n="$(printf '%s\n' "$out" | awk '/^K[0-9]/ { c++ } END { print c + 0 }')"
  [ "$n" -eq 0 ] || cf "$(printf '%s\n' "$out" | awk '/^K[0-9]/ { printf "%s%s", sep, $0; sep = "; " }')"

  # The fixtures: each plants one fault and must draw its own finding.
  local f tag needle
  while IFS=' ' read -r f tag needle; do
    _rd_fixture "$f" "$base" "$fx" || { cf "(instrument) fixture $f could not be planted"; continue; }
    if [ "$f" = F7 ] || [ "$f" = F16 ]; then
      _rd_started "$fx" || cf "$f: a tree past the start of day one was measured as if day one had not begun"
      continue
    fi
    out="$(_rd_check "$fx")"
    if [ "$f" = F11 ]; then
      printf '%s\n' "$out" | awk '/^K[0-9]/ { bad = 1 } /^RAISE dev-dispatched / { r = 1 } END { exit !(r && !bad) }' \
        || cf "$f: a raise with a why was refused or not printed"
      continue
    fi
    printf '%s\n' "$out" | awk -v t="$tag" -v n="$needle" 'index($0, t " ") == 1 && index($0, n) { found = 1 } END { exit !found }' \
      || cf "$f: planted a fault that $tag names, and $tag did not report $needle"
  done <<RD_FIXTURES_EOF
F1 K1 rigor-tiers.md
F2 K2 rigor-tiers.md
F3 K3 product-brainstorming
F4 K5 above its bar
F5 K5 above its bar
F15 K5 qa-dispatched: reads
F6 K4 does not resolve
F7 - -
F16 - -
F8 K1 .claude/roles/dev.md
F9 K1 .claude/roles/dev.md
F10 K6 why is empty
F12 K1 .claude/roles/dev.md
F13 K1 process/MODULES.md
F14 K1 process/contracts/role-gate.md
F11 - -
RD_FIXTURES_EOF
  rm -rf "$base" "$fx"
  finish "$L"
}

# =============================================================================
# CASE — THE BOOTSTRAP SKILL IS GONE, AND ITS ONE KIT RULE IS WHERE EVERY SESSION READS IT.
# `using-skills` was in no role's chain and every session paid its description; its only kit rule, what to do with a skill
# step that waits on a person's reply when nobody is watching, sat behind its own <SUBAGENT-STOP>, so the sessions that needed
# it (a dispatched leg) were told to skip the file. The rule is now a step of the adapter's § Session start.
#   (a) the skill directory is not shipped, and the skills README lists no row for it;
#   (b) the adapter template's Session start names KIT_UNATTENDED=1, ./scripts/ask.sh and the working default.
# =============================================================================
case_the_unattended_reply_wait_rule_is_in_the_adapter_and_the_bootstrap_skill_is_gone() {
  cf_reset
  local L="the using-skills skill directory and its README row are gone, and the adapter template's Session start holds the KIT_UNATTENDED reply-wait rule (ask.sh, the working default)"
  local sk="$REAL_REPO_ROOT/.claude/skills" ad="$REAL_REPO_ROOT/$_RD_ADAPTER" ss
  if [ ! -d "$sk" ] || [ ! -f "$ad" ]; then skp_lived "$L" ".claude/skills or the adapter template is absent from this tree"; return; fi
  [ ! -e "$sk/using-skills" ] || cf "(a) .claude/skills/using-skills is still shipped"
  grep -F 'using-skills' "$sk/README.md" >/dev/null && cf "(a) the skills README still names using-skills"
  ss="$(awk '/^## Session start/ { f = 1; next } f && /^## / { exit } f' "$ad")"
  case "$ss" in *'KIT_UNATTENDED=1'*) ;; *) cf "(b) the adapter's Session start does not name KIT_UNATTENDED=1" ;; esac
  case "$ss" in *'./scripts/ask.sh'*) ;; *) cf "(b) the adapter's Session start does not name ./scripts/ask.sh" ;; esac
  case "$ss" in *'working default'*) ;; *) cf "(b) the adapter's Session start does not say to take the working default" ;; esac
  finish "$L"
}
