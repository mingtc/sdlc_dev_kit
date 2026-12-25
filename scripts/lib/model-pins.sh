# KIT-CLASS: KIT — the model seam's shared reader: the class table, the ladder cells, the pin
#   frontmatter, the record of what set-models.sh last wrote, and the drift report over them.
#   Sourced by scripts/set-models.sh (the one writer of the record) and scripts/check-board.sh
#   arm [s]. See process/contracts/model-provisioning-seam.md.
#
# A work class's (model, effort) is written in two places an adopter can edit by hand: the
# leaf-worker pin (.claude/agents/<file>.md frontmatter) and the ladder row (process/MODELS.md, the
# project's own file; .claude/roles/orchestrator.md § Model & effort contract holds the contract and the
# effort rider). The report below compares the pin with the ladder
# cell when that cell is filled, and with set-models.sh's record when it is not — an unfilled
# cell says nothing to compare against. With neither, the field is counted as not checkable.

# One row per work class: <class>:<ladder label>:<pin file, empty when the class has none>[:optional].
# `optional` marks a pin file whose header declares KIT-DISPOSITION: DELETE-IF-UNUSED: a project that
# removed it has dropped the class, and its absence is not damage.
KIT_MODEL_CLASS_MAP='orchestrator:Orchestrator::
refactorer:Refactorer:refactorer-worker.md:optional
pm-mint:PM-hat mint:pm-mint.md:
spike:Spike / probe:spike-worker.md:
dev:Dev:dev-worker.md:
qa:QA:qa-worker.md:
xs-mechanical:XS / mechanical::
cleanup:Cleanup / classifier:cleanup-worker.md:'
KIT_MODEL_CLASSES="orchestrator refactorer pm-mint spike dev qa xs-mechanical cleanup"
KIT_MODEL_RECORD_NAME="model-pins.record"
KIT_MODEL_LADDER_REL="process/MODELS.md"   # the ladder's rows, under the project's root

# The ladder row is split into cells by lib/board-properties.sh's bp_cells, which keeps a pipe written `\|`
# inside its cell: the one cell reader the board properties and the landing's table reader share, loaded here
# unless the caller already has it. A caller that cannot load it sees this file define nothing.
[ -n "${BP_AWK_CELLS:-}" ] || . "$(dirname "${BASH_SOURCE[0]}")/board-properties.sh" || return 1   # return-class: internal

# kit_model_class_label <class> / kit_model_class_pin <class> — one field of the class's row;
# a class this table does not carry returns 1.
kit_model_class_label() { awk -F: -v c="$1" '$1==c { print $2; f=1; exit } END { exit !f }' <<< "$KIT_MODEL_CLASS_MAP"; }
kit_model_class_pin()   { awk -F: -v c="$1" '$1==c { print $3; f=1; exit } END { exit !f }' <<< "$KIT_MODEL_CLASS_MAP"; }
# kit_model_class_optional <class> — succeeds when the class's pin file may be absent by design.
kit_model_class_optional() { printf '%s\n' "$KIT_MODEL_CLASS_MAP" | awk -F: -v c="$1" '$1==c && $4=="optional" { f=1 } END { exit !f }'; }

# kit_model_effort_rider <orchestrator.md> — the effort the ladder's rider forbids: the first backticked name on
# the `- Never `<effort>` effort` line of its § Model & effort contract. Nothing when no such line exists.
kit_model_effort_rider() {
  awk '/^- Never `[^`]*` effort/ { if (match($0, /`[^`]*`/)) print substr($0, RSTART + 1, RLENGTH - 2); exit }' "$1"
}

# kit_model_claude_dir <root> — the harness directory under <root>: _claude/ in a tree where it
# is still disarmed (the unarmed kit), .claude/ on an adopted tree. Prints nothing when neither
# exists.
kit_model_claude_dir() {
  local d out=""
  for d in "$1/.claude" "$1/_claude"; do [ -d "$d" ] && out="$d"; done
  printf '%s' "$out"
}

# kit_model_ladder_line <ladder file> <ladder label> — the line number of the label's ladder row; nothing when there is none. The one rule
# for which row is a class's: the reader below and every check and write of set-models.sh take their row from it.
# The row opens with the label in bold (however its `| **` is spaced). A remark may follow inside the bold span ("XS / mechanical (any
# role)"), and an `s` may close the label, but any other letter, digit or `_` straight after it makes another word: `DevOps` is not `Dev`. In the first table that
# holds the class, the label alone in bold wins over one with a remark; otherwise the first row does.
# The row stands in the ladder's table: one whose header names Model second and Effort third or, where no header does, the first
# table with a bold row. Rows with no header above them count too. Any other table of the file is the project's own.
# LIMIT: a table with those two headings that stands ABOVE the ladder wins over it, so the ladder is kept the first of them.
kit_model_ladder_line() {
  LC_ALL=C awk -v want="| **$2" "$BP_AWK_CELLS"'
    !/^\|/ { r = 0; next }
    { r++; if (r == 1) kind[++t] = "bare" }
    r == 2 && /^\|[-:|[:space:]]*-[-:|[:space:]]*$/ {
      split("", f); bp_cells(tolower(prev), f)
      kind[t] = (f[3] ~ /model/ && f[4] ~ /effort/) ? "ladder" : "other"
      if (kind[t] == "ladder") named = 1
    }
    { prev = $0; l = $0; sub(/^\|[[:space:]]*/, "| ", l) }
    index(l, "| **") == 1 && !first && kind[t] != "bare" { first = t }
    index(l, want) == 1 {
      c = substr(l, length(want) + 1)
      if (c ~ /^s?([^A-Za-z0-9_]|$)/) { row[++n] = NR; tab[n] = t; alone[n] = (index(c, "**") == 1) }
    }
    END {
      for (i = 1; i <= n; i++) {
        if (kind[tab[i]] == "other" && (named || tab[i] != first)) continue
        if (got && tab[i] != held) break
        if (alone[i]) { print row[i]; exit }
        if (!got) { got = row[i]; held = tab[i] }
      }
      if (got) print got
    }' "$1"
}

# kit_model_ladder_cell <ladder file> <ladder label> <model|effort> — the name in backticks that begins that cell of the label's row
# (kit_model_ladder_line), bold and italic marks aside, as set-models.sh holds a cell to (kit_check_ladder_row); a later name is the owner's
# prose. Nothing when the row is absent, the cell begins otherwise, or it still reads `<fill in…>`.
# A token that holds a pipe written `\|` is read whole, as `a | b`.
kit_model_ladder_cell() {
  local col=3 n
  [ "$3" = effort ] && col=4
  n="$(kit_model_ladder_line "$1" "$2")"
  LC_ALL=C awk -v n="${n:-0}" -v col="$col" "$BP_AWK_CELLS"'
    NR == n {
      bp_cells($0, f)
      c = f[col]
      if (match(c, /^[[:space:]]*[*_]*`[^`]*`/)) { v = substr(c, 1, RSTART + RLENGTH - 2); sub(/^[^`]*`/, "", v); if (v !~ /^<fill in/) print v }
      exit
    }' "$1"
}

# kit_model_row_declared_none <ladder file> <ladder label> — succeeds when the label's row says DECLARED NONE
# anywhere in it: the project has no use for the class, whatever stands round the words.
kit_model_row_declared_none() {
  local n; n="$(kit_model_ladder_line "$1" "$2")"
  LC_ALL=C awk -v n="${n:-0}" 'NR == n && /DECLARED NONE([^A-Za-z0-9_]|$)/ { f = 1 } END { exit !f }' "$1"
}

# kit_model_pin_get <pin file> <model|effort> — the frontmatter value; nothing when absent.
kit_model_pin_get() {
  sed -n "s/^$2:[[:space:]]*//p" "$1" 2>/dev/null | head -1 | sed 's/[[:space:]]*$//'
}

# The record: one line per pin file set-models.sh wrote — <pin file> TAB <model> TAB <effort>.
# set-models.sh is its only writer; a hand edit of a pin never reaches it.
# kit_model_record_set <claude-dir> <pin file> <model> <effort>
kit_model_record_set() {
  local rec="$1/$KIT_MODEL_RECORD_NAME"
  {
    echo "# Written by scripts/set-models.sh: what it last wrote to each pin file. Read by check-board.sh [s]. Do not edit."
    { [ -f "$rec" ] && awk -F'\t' -v p="$2" '/^#/ { next } $1 != p' "$rec"
      printf '%s\t%s\t%s\n' "$2" "$3" "$4"
    } | LC_ALL=C sort
  } > "$rec.new" && mv "$rec.new" "$rec"
}
# kit_model_record_get <claude-dir> <pin file> <model|effort> — nothing when no line names the file.
kit_model_record_get() {
  local col=2
  [ "$3" = effort ] && col=3
  awk -F'\t' -v p="$2" -v col="$col" '/^#/ { next } $1 == p { print $col; exit }' "$1/$KIT_MODEL_RECORD_NAME" 2>/dev/null
}

# kit_model_drift <root> — print one "      – ..." line per pin field that disagrees with the
# ladder cell or, where that cell is unfilled, with the record, and a closing line that counts
# what was compared and what could not be. A class whose row says DECLARED NONE is compared with neither;
# the effort rider is still read in its row and its pin.
# Reads <root> only; it never writes. Sets
# KIT_MODEL_NHITS to the number of disagreements. Returns 1 when <root> has no harness
# directory or no orchestrator.md to read (the rider's home). A missing process/MODELS.md leaves every cell unfilled.
kit_model_drift() {
  local cdir orch lad class label pin f val ladder rec n_lad=0 n_rec=0 n_none=0
  KIT_MODEL_NHITS=0
  cdir="$(kit_model_claude_dir "$1")"
  orch="$cdir/roles/orchestrator.md"
  lad="$1/$KIT_MODEL_LADDER_REL"
  [ -n "$cdir" ] && [ -f "$orch" ] || return 1   # return-class: predicate
  [ -f "$lad" ] || lad=/dev/null
  for class in $KIT_MODEL_CLASSES; do
    pin="$(kit_model_class_pin "$class")"
    [ -n "$pin" ] && [ -f "$cdir/agents/$pin" ] || continue
    label="$(kit_model_class_label "$class")"
    kit_model_row_declared_none "$lad" "$label" && continue
    for f in model effort; do
      val="$(kit_model_pin_get "$cdir/agents/$pin" "$f")"
      ladder="$(kit_model_ladder_cell "$lad" "$label" "$f")"
      if [ -n "$ladder" ]; then
        n_lad=$((n_lad + 1))
        [ "$val" = "$ladder" ] && continue
        echo "      ⚠ $pin $f: the pin says '${val:-<none>}', the ladder's $label row says '$ladder'"
        KIT_MODEL_NHITS=$((KIT_MODEL_NHITS + 1))
        continue
      fi
      rec="$(kit_model_record_get "$cdir" "$pin" "$f")"
      if [ -z "$rec" ]; then n_none=$((n_none + 1)); continue; fi
      n_rec=$((n_rec + 1))
      [ "$val" = "$rec" ] && continue
      echo "      ⚠ $pin $f: the pin says '${val:-<none>}', set-models.sh last wrote '$rec' and the ladder's $label row is unfilled — a hand edit?"
      KIT_MODEL_NHITS=$((KIT_MODEL_NHITS + 1))
    done
  done
  # An effort the ladder's rider forbids, written by hand into a pin or a ladder cell: reported, never a refusal.
  local bad eff
  bad="$(kit_model_effort_rider "$orch")"
  if [ -z "$bad" ]; then
    echo "      – no effort rider in ${orch#"$1"/}; effort not checked (reports only)"
  else
    for class in $KIT_MODEL_CLASSES; do
      label="$(kit_model_class_label "$class")"; pin="$(kit_model_class_pin "$class")"
      eff="$(kit_model_ladder_cell "$lad" "$label" effort)"
      if [ "$eff" = "$bad" ]; then
        echo "      ⚠ the ladder's $label row says effort '$eff', which the ladder's rider forbids"
        KIT_MODEL_NHITS=$((KIT_MODEL_NHITS + 1))
      fi
      [ -n "$pin" ] && [ -f "$cdir/agents/$pin" ] || continue
      eff="$(kit_model_pin_get "$cdir/agents/$pin" effort)"
      if [ "$eff" = "$bad" ]; then
        echo "      ⚠ $pin effort: the pin says '$eff', which the ladder's rider forbids"
        KIT_MODEL_NHITS=$((KIT_MODEL_NHITS + 1))
      fi
    done
  fi
  local n_cmp=$((n_lad + n_rec)) verdict=""
  if [ "$KIT_MODEL_NHITS" -eq 0 ]; then
    if [ "$n_cmp" -gt 0 ]; then verdict=" ✓ all $n_cmp compared field(s) agree"; else verdict=" — nothing was compared, so this is no verdict"; fi
  fi
  echo "      $n_lad pin field(s) compared with the ladder, $n_rec with set-models.sh's record, $n_none not checkable (no filled ladder cell and no record line)$verdict"
}

# kit_model_blank_rows <root> — one line, only when some row of process/MODELS.md's ladder still holds a
# `<fill in…>` cell: how many rows. The ladder is the one table that holds a project's (model, effort) rows;
# set-models.sh fills it, and the line names that command. A row
# carrying `DECLARED NONE` anywhere in it is answered: the project has no use for that class, and the
# row is not counted. Nor is the row of an optional class whose pin file the project removed. A second line
# when orchestrator.md's § Model & effort contract still holds ladder rows: a kit before the move left them there,
# and set-models.sh refuses the tree until they move. Reads <root> only; prints nothing when neither holds.
kit_model_blank_rows() {
  local cdir orch lad n skip="" class label
  cdir="$(kit_model_claude_dir "$1")"
  orch="$cdir/roles/orchestrator.md"
  lad="$1/$KIT_MODEL_LADDER_REL"
  [ -n "$cdir" ] || return 0
  if [ -f "$orch" ] && LC_ALL=C awk '/^## / { s = ($0 ~ /^## Model & effort contract/) } s && /^\|[[:space:]]*\*\*/ { f = 1 } END { exit !f }' "$orch"; then
    echo "      ⚠ ladder rows still stand in ${orch#"$1"/} § Model & effort contract; they belong in $KIT_MODEL_LADDER_REL, and set-models.sh refuses until they move (kit-upgrade.sh moves them; reports only)"
  fi
  [ -f "$lad" ] || return 0
  for class in $KIT_MODEL_CLASSES; do
    kit_model_class_optional "$class" || continue
    [ -f "$cdir/agents/$(kit_model_class_pin "$class")" ] && continue
    label="$(kit_model_class_label "$class")"
    skip="${skip:+$skip|}$label"
  done
  n="$(LC_ALL=C awk -v skip="$skip" '
    BEGIN { k = split(skip, L, "|") }
    /^\|/ && /<fill in/ && !/DECLARED NONE([^A-Za-z0-9_]|$)/ {
      l = $0; sub(/^\|[[:space:]]*/, "| ", l)
      for (i = 1; i <= k; i++) if (index(l, "| **" L[i]) == 1) next
      c++
    }
    END { print c + 0 }' "$lad")"
  [ "$n" -gt 0 ] || return 0
  echo "      ⚠ $n ladder row(s) of $KIT_MODEL_LADDER_REL still \`<fill in>\`: run ./scripts/set-models.sh (the operator's act: file it through ./scripts/ask.sh and carry on), or write \`DECLARED NONE\` in a row this project has no use for (reports only)"
}
