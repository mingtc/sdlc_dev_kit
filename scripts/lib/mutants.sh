# KIT-CLASS: KIT — QA-authored mutants the landing gate executes: the one reader, the static checks and the run. See process/EXTRACTION.md.
# =============================================================================
# scripts/lib/mutants.sh — sourced by scripts/finish-pr.sh (after lib/qa-gate.sh), never run on its own.
#
# A MUTANT is one text file, dev/evidence/<card id>/mutants/<AC id>-<nn>.patch: three header lines, a blank line, then the output of
# `git diff`. The format has ONE home, dev/evidence/README.md. QA commits the files ON THE TRUNK, and the gate reads them, the declared
# command and the card from the trunk's tip with `git show`, never from the branch: a branch can neither delete a mutant nor declare, undeclare
# or alter the command it is judged by.
#
#   kit_mutant_gate <repo> <remote trunk ref> <card id> <branch rev> <run|key|plan> [<slice's parent id>]
#       a slice (subtask.sh move <id> qa_complete, only when the slice has a branch of its own) passes its parent's id as the sixth argument: the card is the slice's, read at the trunk under
#       progress/subtasks/<parent>/ (never under progress/dev_complete/), the runs are the same ones a landing makes on <branch rev>, and a refusal's Next names the slice's move to re-run.
#       A slice has no squash, but it does take the kanban lock, so the move runs the gate BEFORE the lock and asks for `key` again under it, as a landing does.
#       plan  what `finish-pr.sh --dry-run` calls: the same arming checks as run, then one `MUTANT_CHECK (dry run): armed` line saying what would
#             run, or the `did not run` line when the lever is off; it runs no command and writes nothing.
#       key   prints the hash of every input the check reads; the landing computes it before the lock and again under it.
#       run   arms the lever or says why not, and when it is armed runs the static checks and then the declared command on a plain export of
#             the branch (no .git, so nothing in the repository is touched and a kill leaves nothing to undo): once on the unmutated export
#             (a red baseline means nothing measured), then once with each mutant applied. A surviving mutant, one that dies for another
#             reason than the boundary it names, an unusable patch and a run that could not be made are each refused with their own rule id
#             and a printed route; it prints one MUTANT_CHECK line otherwise. It sets KIT_MUTANT_KEY.
#
# THE CHECK ONLY ADDS REFUSALS: it never turns a refusal into a pass, and a bogus kill is no worse than no mutant. Without MUTANT_CMD in the
# trunk's scripts/config.sh (or with CODE_GLOBS or TEST_GLOBS declared empty, or a branch that changes no CODE_GLOBS path) it prints a
# `did not run` line and refuses nothing: the lever is off, and the line says so, never a silent pass.
# =============================================================================

# _mut_cfg <repo> <trunk ref> <file> — the trunk's scripts/config.sh copied to <file>; empty when the trunk has none.
_mut_cfg() { git -C "$1" show "$2:scripts/config.sh" > "$3" 2>/dev/null || : > "$3"; }

# _mut_globs <config file> <NAME> — the declared globs of an array, one a line; prints `D` when the array is declared empty on purpose.
_mut_globs() { kit_glob_array "$2" "$1" 2>/dev/null | sed -n 's/^E|//p;s/^D$/D/p'; }

# _mut_under_glob <path> <glob file> — status 0 when <path> matches one of the globs in <glob file>.
_mut_under_glob() {
  local _p="$1" _g
  while IFS= read -r _g; do
    [ -n "$_g" ] && [ "$_g" != D ] || continue
    case "$_p" in $_g) return 0 ;; esac
  done < "$2"
  return 1   # return-class: predicate
}

# _mut_ps_table — the process table as `<pid> <ppid>` lines (a header line, where a spelling prints one, is skipped by the reader). Three spellings of one table, the first that answers:
# BSD and GNU `ps -axo pid=,ppid=`; procps' `-eo pid,ppid`; and busybox's `-o pid,ppid` (it has neither -a/-x nor -e, and lists every process). macOS has no /proc to fall back to, so
# the fallback is another spelling, not a directory read. When none answers the table is empty, and the walk finds the recorded pid alone.
_mut_ps_table() {
  ps -axo pid=,ppid= 2> /dev/null || ps -eo pid,ppid 2> /dev/null || ps -o pid,ppid 2> /dev/null || true
}
# _mut_tree <pid> — <pid> and every process below it, one pid a line, read from the process table by parent pid: what this run started, and nothing it matched by name.
_mut_tree() {
  _mut_ps_table | awk -v r="$1" '
    $1 ~ /^[0-9]+$/ { pid[NR] = $1; par[$1] = $2 }
    END { seen[r] = 1; grew = 1
          while (grew) { grew = 0; for (i = 1; i <= NR; i++) { c = pid[i]; if (!(c in seen) && (par[c] in seen)) { seen[c] = 1; grew = 1 } } }
          for (c in seen) print c }'
}
# _mut_kill_tree <pid> — TERM, then KILL, to the pids of _mut_tree <pid>: a hung command's own children and grandchildren go with it.
_mut_kill_tree() {
  local list p
  list="$(_mut_tree "$1")"
  for p in $list; do kill -TERM "$p" 2> /dev/null || true; done
  sleep 0.3
  for p in $list; do kill -KILL "$p" 2> /dev/null || true; done
}

# _mut_bounded <limit seconds> <dir> <command> <out file> — the command in <dir>, output to <out file>, killed at the limit. Status 124 on a timeout.
_mut_bounded() {
  local lim="$1" dir="$2" cmd="$3" out="$4" pid ticks=0 max rc=0
  max=$(( lim * 5 ))
  ( cd "$dir" && sh -c "$cmd" < /dev/null > "$out" 2>&1 ) &
  pid=$!
  while kill -0 "$pid" 2> /dev/null; do
    if [ "$ticks" -ge "$max" ]; then
      _mut_kill_tree "$pid"
      wait "$pid" > /dev/null 2>&1 || true
      return 124   # return-class: relay
    fi
    sleep 0.2; ticks=$((ticks + 1))
  done
  wait "$pid" || rc=$?
  return "$rc"   # return-class: relay
}

# _mut_sum <tree> <numstat file> — one hash of the bytes of every file a patch names, as the export holds them now ("missing" for one it does not).
_mut_sum() {
  local a d f
  while IFS=$'\t' read -r a d f; do
    [ -n "$f" ] || continue
    if [ -f "$1/$f" ]; then git hash-object --no-filters -- "$1/$f" 2> /dev/null || echo unreadable; else echo missing; fi
  done < "$2" | git hash-object --stdin 2> /dev/null
}

# _mut_field <patch file> <Name> — the header line `Name: value`, trimmed; empty when absent.
_mut_field() { sed -n "1,/^\$/{s/^$2:[[:space:]]*//p;}" "$1" | sed -n '1p' | sed -E 's/[[:space:]]+$//'; }

# _MUT_FAIL_RE — the ONE list of the words that name a failure, each after a non-letter or at the start of the lowercased line, `red` only as a whole word. Read by
# _mut_red_line below; state a change to the list here and nowhere else.
_MUT_FAIL_RE='(^|[^a-z])(fail|error|panic|assert|expected|not ok|red([^a-z]|$))'

# _mut_clip <text> <n> — the first <n> CHARACTERS of <text>, never a piece of one: under a UTF-8 locale (chosen here, whatever the caller's locale is) bash counts
# characters where `cut -c` may count bytes and print the half of a multibyte one. With no UTF-8 locale on the host it is `cut -c`, which is what the host can do.
_mut_clip() {
  local loc="" l
  for l in en_US.UTF-8 C.UTF-8; do [ "$(LC_ALL=$l locale charmap 2> /dev/null)" = UTF-8 ] && { loc="$l"; break; }; done
  if [ -n "$loc" ]; then ( LC_ALL="$loc"; printf '%s' "${1:0:$2}" ); else printf '%s' "$1" | cut -c1-"$2"; fi
}

# _mut_red_line <mutant run output> <unmutated run output> — what a mutant-wrong-red refusal shows QA, and nothing else: it decides nothing.
# The first line of the mutant's run that the unmutated run did not print AND that names a failure (_MUT_FAIL_RE): a test runner's green timing line is new on
# every run but names none, and a line both runs print is not what the mutant changed. A green summary that carries both a failure word and a varying time
# ("3 passed, 0 failed in 1.2s") IS such a line, so it is shown as what it is, the first new line naming a failure word, not as a red line. With no such line it says
# so and gives the run's last line. The unmutated run's path goes to awk through the environment, not -v, which reads backslash escapes in a path.
_mut_red_line() {
  local l
  l="$(_MUT_BASE="$2" _MUT_RE="$_MUT_FAIL_RE" awk 'BEGIN { base = ENVIRON["_MUT_BASE"]; while ((getline b < base) > 0) seen[b] = 1 }
    !($0 in seen) && tolower($0) ~ ENVIRON["_MUT_RE"] { print; exit }' "$1" 2>/dev/null)"
  if [ -n "$l" ]; then printf 'the first new line naming a failure word was: %s' "$(_mut_clip "$l" 160)"
  else printf 'no new line of its output names a failure; its last line was: %s' "$(_mut_clip "$(tail -n 1 "$1")" 160)"; fi
}

# _mut_ids <card file> <any|pass> — the AC ids of the card's verdict table (shadow-check excluded), those whose verdict is PASS or PASS_AC_CORRECTED with `pass`.
# A function and not a substitution: bash 3.2 misreads the `)` of a case pattern inside `$( )`.
_mut_ids() {
  local row v id
  while IFS= read -r row; do
    [ -n "$row" ] || continue
    id="$(kit_md_row_cell "$row" 1)"
    [ "$id" != shadow-check ] || continue
    if [ "$2" = pass ]; then
      v="$(kit_md_row_cell "$row" 2 | tr -d '`*')"
      case "$v" in PASS|PASS_AC_CORRECTED) printf '%s\n' "$id" ;; esac
    else
      printf '%s\n' "$id"
    fi
  done <<< "$(kit_qa_verdict_rows "$1")"
}

# kit_mutant_slice_card <repo> <trunk ref> <slice id> <parent id> — the path, on the trunk, of the slice's card in whatever column it sits (progress/subtasks/<parent>/<status>/<id>-<slug>.md): one
# path, or nothing when no card or more than one is named for the slice. The gate reads the card there, and so does the slice's move, which asks which branch to run the mutants on before the lock.
kit_mutant_slice_card() {
  git -C "$1" -c core.quotePath=off ls-tree -r --name-only "$2" "progress/subtasks/${4}/" 2>/dev/null | LC_ALL=C awk -v id="$3" '
    { m = split($0, a, "/"); if (m == 5 && substr(a[5], 1, length(id) + 1) == id "-" && a[5] ~ /[.]md$/) { c[++n] = $0 } }
    END { if (n == 1) print c[1] }'
}

kit_mutant_gate() {
  local repo="$1" trunk="$2" id="$3" rev="$4" mode="${5:-run}" slice_parent="${6:-}"
  _MUT_RERUN="finish-pr.sh"; [ -z "$slice_parent" ] || _MUT_RERUN="the slice's move (./scripts/subtask.sh move ${id} qa_complete --role QA)"
  local tmp cfg cmd cg tg card_rel card_file mdir f key_in cmd_text prep n
  tmp="$(mktemp -d "${TMPDIR:-/tmp}/finish-pr-mutants.XXXXXX" 2>/dev/null)" || {
    # a lever that is off needs no scratch directory, so its absence refuses nothing: the trunk's config is read through a pipe, and only a declared command makes this a refusal
    if ! git -C "$repo" show "$trunk:scripts/config.sh" 2>/dev/null | LC_ALL=C awk '/^MUTANT_CMD=\047[^\047]/ { f = 1 } END { exit !f }'; then
      KIT_MUTANT_KEY="unreadable"; KIT_MUTANT_CMDSET=""
      [ "$mode" = key ] || echo "MUTANT_CHECK: did not run — MUTANT_CMD is not set in scripts/config.sh (the lever is off)"
      return 0
    fi
    [ "$mode" = key ] && { KIT_MUTANT_KEY="unreadable"; return 0; }
    kit_refuse 1 mutant-check-could-not-run \
      "Error: could not make a scratch directory for the mutant check." \
      "Next: free disk space or make the temporary directory (TMPDIR) writable, then re-run ${_MUT_RERUN:-finish-pr.sh}. NOTHING WAS CHANGED."
  }
  cfg="$tmp/config.sh"; _mut_cfg "$repo" "$trunk" "$cfg"
  cmd="$(kit_declared_value "$cfg" MUTANT_CMD 2>/dev/null || true)"
  prep="$(kit_declared_value "$cfg" POST_MERGE_PREP 2>/dev/null || true)"
  KIT_MUTANT_CMDSET="$cmd"   # the caller reads it: a key that moved matters only where the lever is on
  cg="$tmp/code.globs"; tg="$tmp/test.globs"
  _mut_globs "$cfg" CODE_GLOBS > "$cg"; _mut_globs "$cfg" TEST_GLOBS > "$tg"
  card_file="$tmp/card.md"; : > "$card_file"
  if [ -n "$slice_parent" ]; then
    # A slice's card is under progress/subtasks/<parent>/<status>/ on the trunk, in whatever column it sits: one file named for the slice, or none.
    card_rel="$(kit_mutant_slice_card "$repo" "$trunk" "$id" "$slice_parent")"
  else
    card_rel="$(git -C "$repo" -c core.quotePath=off ls-tree --name-only "$trunk" progress/dev_complete/ 2>/dev/null | sed -n "s|^progress/dev_complete/\\(${id}-.*\\.md\\)\$|progress/dev_complete/\\1|p" | sed -n '1p')"
  fi
  [ -z "$card_rel" ] || git -C "$repo" show "$trunk:$card_rel" > "$card_file" 2>/dev/null || true
  mdir="dev/evidence/$id/mutants"
  git -C "$repo" -c core.quotePath=off ls-tree -r "$trunk" -- "$mdir/" 2>/dev/null | sed 's/^[0-7]* blob //' | LC_ALL=C sort > "$tmp/listing"   # "<blob>TAB<path>"

  # THE KEY: everything the check reads. A landing computes it before the lock (the runs are slow and the lock is not) and under it; a difference
  # means a mutant, the declared command or the card moved between the two, and the results do not stand.
  { printf 'rev %s\ncmd %s\nprep %s\nverify %s\n' "$rev" "$cmd" "$prep" "$(git -C "$repo" rev-parse --verify --quiet "$trunk:scripts/verify.sh" 2>/dev/null || echo none)"
    cat "$cg" "$tg" "$tmp/listing"
    kit_qa_verdict_rows "$card_file" | while IFS= read -r _r; do printf '%s %s\n' "$(kit_md_row_cell "$_r" 1)" "$(kit_md_row_cell "$_r" 2)"; done; } > "$tmp/key.in"
  KIT_MUTANT_KEY="$(git hash-object --stdin < "$tmp/key.in" 2>/dev/null || echo unreadable)"
  if [ "$mode" = key ]; then rm -rf "$tmp"; return 0; fi

  # ARMED? Each missing piece says so, and none refuses.
  if [ -z "$card_rel" ] && [ -n "$slice_parent" ]; then
    echo "MUTANT_CHECK: did not run — the slice's card is not under progress/subtasks/${slice_parent}/ on the trunk, so there is no card to run the mutants against"
    rm -rf "$tmp"; return 0
  fi
  if [ -z "$card_rel" ]; then
    # With the lever declared, say so: the same words before any card sits in the column read alike in the arm that has the command and the arm that has not.
    if [ -n "$cmd" ]; then
      echo "MUTANT_CHECK: did not run — MUTANT_CMD is armed (${cmd}), but the card is not in progress/dev_complete/ on the trunk, so there is no card to run it against"
    else
      echo "MUTANT_CHECK: did not run — the card is not in progress/dev_complete/ on the trunk"
    fi
    rm -rf "$tmp"; return 0
  fi
  if [ -z "$cmd" ]; then
    echo "MUTANT_CHECK: did not run — MUTANT_CMD is not set in scripts/config.sh (the lever is off)"; rm -rf "$tmp"; return 0
  fi
  if ! [ -s "$cg" ] || [ "$(sed -n '1p' "$cg")" = D ] || ! [ -s "$tg" ] || [ "$(sed -n '1p' "$tg")" = D ]; then
    echo "MUTANT_CHECK: did not run — CODE_GLOBS and TEST_GLOBS must both be declared and non-empty in scripts/config.sh (the path rule needs both)"; rm -rf "$tmp"; return 0
  fi
  git -C "$repo" -c core.quotePath=off diff --no-renames --name-only "$trunk...$rev" 2>/dev/null > "$tmp/changed"
  n=0; while IFS= read -r f; do [ -n "$f" ] || continue; _mut_under_glob "$f" "$cg" && n=$((n + 1)); done < "$tmp/changed"
  if [ "$n" -eq 0 ]; then
    echo "MUTANT_CHECK: did not run — the branch changes no CODE_GLOBS path (no code change)"; rm -rf "$tmp"; return 0
  fi
  if [ "$mode" = plan ]; then
    echo "MUTANT_CHECK (dry run): armed — MUTANT_CMD would run once on the unmutated export of the branch and once for each of the $(grep -c '[.]patch$' "$tmp/listing") mutant file(s) on the trunk, before the lock"
    rm -rf "$tmp"; return 0
  fi
  local rc=0 sub _kq_t _kq_h _kq_i
  # THE CARD'S OWN VERDICT COMES FIRST: a card the table refuses (a FAIL row, a HUMAN_NEEDED row, no evidence) is refused for that reason, without paying for the runs
  ( kit_qa_verdict_check "$card_file" "$id" "$repo" "$rev" "$trunk" ) || { rc=$?; rm -rf "$tmp"; exit "$rc"; }
  # THE RUNS ARE A BACKGROUND JOB WITH A RECORDED PID, so a TERM, HUP or INT to this script (before the lock, nothing else is armed) reaps the run's whole tree and removes
  # the scratch directory; a refusal inside exits the job with its status, and the directory is removed here whichever way it ended.
  # the traps come BEFORE the job starts: a signal between the two would otherwise orphan the run (an empty $sub is skipped)
  # the wait in a trap is `|| true`: finish-pr.sh runs under set -e, and the killed job's status would end the trap before the rm
  _kq_t="$(trap -p TERM)"; _kq_h="$(trap -p HUP)"; _kq_i="$(trap -p INT)"; sub=""
  trap '[ -z "$sub" ] || { _mut_kill_tree "$sub"; wait "$sub" 2> /dev/null || true; }; rm -rf "$tmp"; exit 143' TERM
  trap '[ -z "$sub" ] || { _mut_kill_tree "$sub"; wait "$sub" 2> /dev/null || true; }; rm -rf "$tmp"; exit 129' HUP
  trap '[ -z "$sub" ] || { _mut_kill_tree "$sub"; wait "$sub" 2> /dev/null || true; }; rm -rf "$tmp"; exit 130' INT
  ( _mut_armed "$repo" "$trunk" "$id" "$rev" "$tmp" "$cmd" "$prep" "$cg" "$tg" "$card_file" "$mdir" ) &
  sub=$!
  wait "$sub" || rc=$?
  eval "${_kq_t:-trap - TERM}"; eval "${_kq_h:-trap - HUP}"; eval "${_kq_i:-trap - INT}"
  rm -rf "$tmp"
  [ "$rc" -eq 0 ] || exit "$rc"
  return 0
}

# _mut_check_patch <repo> <patch file> <name> <ids or "-"> <test-glob file> — the checks on ONE mutant file that need the file alone (and the card's AC ids, unless <ids> is `-`, as
# at a commit, where the card is not in hand): the header, `Expect:` not `?`, AC binding, a diff after the header, `git apply --numstat` reading it, no create, delete or rename,
# no test or gate path, at most 10 changed lines. It sets _MUT_AC, _MUT_BOUNDARY and _MUT_EXPECT, writes <file>.diff and <file>.num, and puts every finding in _MUT_PROB, one
# `  <name>: <reason>` line each. It returns 1 for a fault that leaves nothing to count (the caller does not count the file), 0 otherwise. It runs no mutant.
# THE PATCH IS READ AT <repo>'S ROOT: `git apply` run in a subdirectory of a work tree applies a patch relative to that subdirectory and skips every path outside it, so a
# landing or a move started there would read a correct mutant as no patch at all.
_mut_check_patch() {
  local repo="$1" p="$2" nm="$3" ids="$4" tg="$5" lines a d f
  case "$p" in /*) ;; *) p="$PWD/$p" ;; esac   # `git -C` reads a relative path from <repo>: a relative TMPDIR would name another file
  _MUT_PROB=""; _MUT_AC="$(_mut_field "$p" AC)"; _MUT_BOUNDARY="$(_mut_field "$p" Boundary)"; _MUT_EXPECT="$(_mut_field "$p" Expect)"
  # One surrounding pair of double quotes is not part of the text (dev/evidence/README.md writes the example quoted): what is left is matched literally.
  case "$_MUT_EXPECT" in \"*\") _MUT_EXPECT="${_MUT_EXPECT#\"}"; _MUT_EXPECT="${_MUT_EXPECT%\"}" ;; esac
  if [ -z "$_MUT_AC" ] || [ -z "$_MUT_BOUNDARY" ] || [ -z "$_MUT_EXPECT" ]; then _MUT_PROB="  ${nm}: the header needs AC:, Boundary: and Expect: lines"$'\n'; return 1; fi
  if [ "$_MUT_EXPECT" = '?' ]; then _MUT_PROB="  ${nm}: Expect: ? — QA has not run the mutant and copied the red line it produces"$'\n'; return 1; fi
  if [ "$ids" != "-" ] && ! grep -qxF -- "$_MUT_AC" <<< "$ids"; then _MUT_PROB="  ${nm}: AC: ${_MUT_AC} is not an AC id on the card"$'\n'; return 1; fi
  sed -n '/^diff --git /,$p' "$p" > "$p.diff"
  [ -s "$p.diff" ] || { _MUT_PROB="  ${nm}: no diff after the header"$'\n'; return 1; }
  if ! git -C "$repo" -c core.quotePath=off apply --numstat "$p.diff" > "$p.num" 2>/dev/null || [ ! -s "$p.num" ]; then _MUT_PROB="  ${nm}: git cannot read it as a patch"$'\n'; return 1; fi
  git -C "$repo" apply --summary "$p.diff" 2>/dev/null | grep -E '^ (create|delete|rename) ' > /dev/null && { _MUT_PROB="  ${nm}: creates, deletes or renames a file (a mutant changes lines)"$'\n'; return 1; }
  lines=0
  while IFS=$'\t' read -r a d f; do
    case "$a$d" in *[!0-9]*) lines=999 ;; *) lines=$((lines + a + d)) ;; esac
    if _mut_under_glob "$f" "$tg" || [ "$f" = scripts/verify.sh ] || [ "$f" = scripts/config.sh ]; then _MUT_PROB="${_MUT_PROB}  ${nm}: touches ${f}, a test or gate path (a mutant may change code only)"$'\n'; fi
  done < "$p.num"
  [ "$lines" -le 10 ] || _MUT_PROB="${_MUT_PROB}  ${nm}: changes ${lines} lines (the cap is 10)"$'\n'
  return 0
}

# _mut_static <repo> <trunk rev> <tmp> <test-glob file> <card file> <full|structure> — the static checks on QA's mutant files under <tmp>/listing (the trunk's `ls-tree` of the card's
# mutants directory): collected, not stopped at the first. It writes <tmp>/bad (one `  <file>: <reason>` line each, empty when nothing is wrong), <tmp>/waived (the AC ids a
# waiver covers) and <tmp>/ntotal. `full` adds the coverage rule (every PASS row has a mutant or a waiver), which only a landing that changes code can ask; `structure` is what
# the mover, a slice's move and the upgrade probe can ask of the files alone. It runs no mutant and executes no declared command; the caller sets a git ceiling.
_mut_static() {
  local repo="$1" trunk="$2" tmp="$3" tg="$4" card_file="$5" mode="$6"
  local blob path p ac boundary expect per_ac bad="" ids pass_ids waived="" n_total=0 line
  : > "$tmp/patches"; : > "$tmp/waivers"
  # THE EXPORT HAS NO .git, AND NO REPOSITORY ABOVE IT MAY BE FOUND: a TMPDIR inside a work tree would otherwise let `git apply` see that repository, ignore the patch's
  # paths and exit 0, and the mutant would "survive" without ever being applied. Every git call here and the declared command inherit the ceiling.
  GIT_CEILING_DIRECTORIES="$(cd "$tmp" && pwd -P)"; export GIT_CEILING_DIRECTORIES
  while IFS=$'\t' read -r blob path; do
    case "$path" in
      */waivers.txt) git -C "$repo" show "$trunk:$path" > "$tmp/waivers" 2>/dev/null || true ;;
      *.patch) printf '%s\n' "$path" >> "$tmp/patches" ;;
    esac
  done < "$tmp/listing"
  ids="$(_mut_ids "$card_file" any)"
  pass_ids="$(_mut_ids "$card_file" pass)"

  # ── the static checks: collected, not stopped at the first ────────────────────
  : > "$tmp/ac-count"
  while IFS= read -r path; do
    [ -n "$path" ] || continue
    p="$tmp/m-$(printf '%s' "${path##*/}" | tr -c 'A-Za-z0-9._-' '_')"
    git -C "$repo" show "$trunk:$path" > "$p" 2>/dev/null || { bad="${bad}  ${path##*/}: could not be read at the trunk"$'\n'; continue; }
    _mut_check_patch "$repo" "$p" "${path##*/}" "$ids" "$tg" || { bad="${bad}${_MUT_PROB}"; continue; }
    bad="${bad}${_MUT_PROB}"
    ac="$_MUT_AC"; boundary="$_MUT_BOUNDARY"; expect="$_MUT_EXPECT"
    printf '%s\t%s\t%s\t%s\n' "$ac" "$path" "$boundary" "$expect" >> "$tmp/ac-count"
    n_total=$((n_total + 1))
  done < "$tmp/patches"
  while IFS= read -r ac; do
    [ -n "$ac" ] || continue
    per_ac="$(awk -F'\t' -v a="$ac" '$1 == a' "$tmp/ac-count" | awk 'END { print NR + 0 }')"
    [ "$per_ac" -le 4 ] || bad="${bad}  ${ac}: ${per_ac} mutants (the cap is 4 for one AC)"$'\n'
  done <<< "$(awk -F'\t' '{ print $1 }' "$tmp/ac-count" | sort -u)"
  [ "$n_total" -le 12 ] || bad="${bad}  the card has ${n_total} mutants (the cap is 12)"$'\n'
  if [ "$mode" = full ]; then
    while IFS= read -r ac; do
      [ -n "$ac" ] || continue
      if awk -F'\t' -v a="$ac" '$1 == a { f = 1 } END { exit !f }' "$tmp/ac-count"; then continue; fi
      line="$(sed -n "s/^${ac}:[[:space:]]*//p" "$tmp/waivers" | sed -n '1p')"
      if [ "$(printf '%s' "$line" | wc -w | tr -d ' ')" -ge 2 ]; then waived="${waived}${waived:+, }${ac}"
      else bad="${bad}  ${ac}: a PASS row with no mutant and no waiver (waivers.txt: \"${ac}: <a reason of at least two words>\")"$'\n'; fi
    done <<< "$pass_ids"
  fi
  printf '%s' "$bad" > "$tmp/bad"; printf '%s' "$waived" > "$tmp/waived"; printf '%s' "$n_total" > "$tmp/ntotal"
  return 0
}

# _mut_armed — the static checks, then the runs. Not for callers: kit_mutant_gate is the entry, and its scratch directory is <tmp>.
_mut_armed() {
  local repo="$1" trunk="$2" id="$3" rev="$4" tmp="$5" cmd="$6" prep="$7" cg="$8" tg="$9" card_file="${10}" mdir="${11}"
  local blob path p ac boundary expect lines per_ac bad="" ids pass_ids waived="" counts="" n_total=0 line row v a d
  local tree="$tmp/tree" t0 t1 base_s lim bout rc survivors="" wrong="" n_killed=0 nm before prc phint
  _mut_static "$repo" "$trunk" "$tmp" "$tg" "$card_file" full
  bad="$(cat "$tmp/bad")"; waived="$(cat "$tmp/waived")"; n_total="$(cat "$tmp/ntotal")"
  GIT_CEILING_DIRECTORIES="$(cd "$tmp" && pwd -P)"; export GIT_CEILING_DIRECTORIES
  if [ -n "$bad" ]; then
    kit_refuse 1 mutant-unusable \
      "Error: ${id}'s mutants under ${mdir}/ at the trunk cannot be used, or a PASS row has neither a mutant nor a waiver:" \
      "$(printf '%s' "$bad" | sed 's/^/    /')" \
      "Next: QA fixes each file named above on the trunk (./scripts/register-commit.sh --role QA --message \"<what changed>\" <paths>); the format is in dev/evidence/README.md. NOTHING WAS CHANGED."
  fi

  # ── the runs ──────────────────────────────────────────────────────────────────
  mkdir -p "$tree" || kit_refuse 1 mutant-check-could-not-run "Error: could not make the scratch export for the mutant check." "Next: free disk space, then re-run. NOTHING WAS CHANGED."
  # the directory is entered by the subshell, not named to tar with -C: GNU tar unquotes a name, so a backslash in a TMPDIR path (a `\t` in it) became a TAB there and the export failed
  if ! { git -C "$repo" archive "$rev" | ( cd "$tree" && tar -x ); } 2>/dev/null; then
    kit_refuse 1 mutant-check-could-not-run \
      "Error: could not export the branch at ${rev:0:9} to run the mutants in." \
      "Next: check that tar is available and the temporary directory (TMPDIR) has room, then re-run ${_MUT_RERUN:-finish-pr.sh}. NOTHING WAS CHANGED."
  fi
  # the trunk's runner judges, as at the pre-merge gate: a branch that loosens scripts/verify.sh cannot loosen what it is mutated against
  if git -C "$repo" cat-file -e "$trunk:scripts/verify.sh" 2>/dev/null; then
    mkdir -p "$tree/scripts"; git -C "$repo" show "$trunk:scripts/verify.sh" > "$tree/scripts/verify.sh" 2>/dev/null && chmod +x "$tree/scripts/verify.sh"
  fi
  prc=0
  [ -z "$prep" ] || ( cd "$tree" && sh -c "$prep" < /dev/null ) > /dev/null 2>&1 || prc=$?
  if [ "$prc" -ne 0 ]; then
    phint="$(kit_prep_rc_hint "$prc")"
    kit_refuse 1 mutant-check-could-not-run \
      "Error: POST_MERGE_PREP exited ${prc} in the export of ${rev:0:9}, so the mutants did not run." \
      ${phint:+"$phint"} \
      "Next: fix POST_MERGE_PREP in scripts/config.sh on the trunk (the operator's act: file it through ./scripts/ask.sh and carry on), then re-run ${_MUT_RERUN:-finish-pr.sh}. NOTHING WAS CHANGED."
  fi
  bout="$tmp/baseline.out"; t0="$(date +%s)"
  rc=0; _mut_bounded 3600 "$tree" "$cmd" "$bout" || rc=$?
  t1="$(date +%s)"; base_s=$((t1 - t0))
  if [ "$rc" -eq 124 ]; then
    kit_refuse 1 mutant-check-could-not-run \
      "Error: MUTANT_CMD (${cmd}) TIMED OUT after an hour on the UNMUTATED export of ${rev:0:9}, so no result on a mutant would mean anything." \
      "Next: the project owner shortens MUTANT_CMD (it should be the quick gate), then re-run. NOTHING WAS CHANGED."
  fi
  if [ "$rc" -ne 0 ]; then
    kit_refuse 1 mutant-check-could-not-run \
      "Error: MUTANT_CMD (${cmd}) exited ${rc} on the UNMUTATED export of ${rev:0:9}, so no result on a mutant would mean anything." \
      "       Last output: $(tail -n 3 "$bout" | tr '\n' ' ' | cut -c1-240)" \
      "Next: the project owner makes MUTANT_CMD green on a plain export of the branch (an export has no .git and no untracked file; PREP is POST_MERGE_PREP), then re-run. NOTHING WAS CHANGED."
  fi
  lim=$(( base_s * 3 )); [ "$lim" -ge "${KIT_MUTANT_MIN_SECONDS:-60}" ] || lim="${KIT_MUTANT_MIN_SECONDS:-60}"   # the floor is a test seam
  while IFS=$'\t' read -r ac path boundary expect; do
    [ -n "$ac" ] || continue
    p="$tmp/m-$(printf '%s' "${path##*/}" | tr -c 'A-Za-z0-9._-' '_')"
    nm="${path##*/}"
    if grep -qF -- "$expect" "$bout"; then bad="${bad}  ${nm}: its Expect: text already appears in the output of the unmutated run, so it proves nothing"$'\n'; continue; fi
    if ! ( cd "$tree" && git apply --check "$p.diff" ) > /dev/null 2>&1; then
      bad="${bad}  ${nm}: does not apply to the branch at ${rev:0:9} (Dev moved the lines it names; QA re-cuts it at the branch tip)"$'\n'; continue
    fi
    before="$(_mut_sum "$tree" "$p.num")"
    if ! ( cd "$tree" && git apply "$p.diff" ) > /dev/null 2>&1 || [ "$(_mut_sum "$tree" "$p.num")" = "$before" ]; then
      ( cd "$tree" && git apply -R "$p.diff" ) > /dev/null 2>&1 || true
      bad="${bad}  ${nm}: applying it changed no byte of the export (the file it names is not the one the branch holds)"$'\n'; continue
    fi
    rc=0; _mut_bounded "$lim" "$tree" "$cmd" "$tmp/run.out" || rc=$?
    if ! ( cd "$tree" && git apply -R "$p.diff" ) > /dev/null 2>&1; then
      kit_refuse 1 mutant-check-could-not-run \
        "Error: ${nm} could not be taken back out of the scratch export (git apply -R failed), so the next result would mean nothing." \
        "Next: re-run ${_MUT_RERUN:-finish-pr.sh}; if it fails the same way, the project owner reads ${tree}, a plain directory made for this run, and the patch's last hunk. NOTHING WAS CHANGED."
    fi
    if [ "$rc" -eq 124 ]; then
      kit_refuse 1 mutant-check-could-not-run \
        "Error: MUTANT_CMD did not finish within ${lim}s with ${nm} applied (the unmutated run took ${base_s}s). A hang names no assertion, so it is not a kill." \
        "Next: QA replaces the mutant with one that fails by assertion, or the project owner shortens MUTANT_CMD. NOTHING WAS CHANGED."
    elif [ "$rc" -eq 0 ]; then
      survivors="${survivors}  ${nm} (${ac}: ${boundary}) — MUTANT_CMD still exits 0 with it applied"$'\n'
    elif grep -qF -- "$expect" "$tmp/run.out"; then
      n_killed=$((n_killed + 1)); counts="${counts}${ac} "
    else
      wrong="${wrong}  ${nm} (${ac}) — red, but not on the Expect: text; $(_mut_red_line "$tmp/run.out" "$bout")"$'\n'
    fi
  done < "$tmp/ac-count"
  if [ -n "$bad" ]; then
    kit_refuse 1 mutant-unusable \
      "Error: ${id}'s mutants cannot be run against the branch at ${rev:0:9}:" \
      "$(printf '%s' "$bad" | sed 's/^/    /')" \
      "Next: QA re-cuts each file named above on the trunk at the branch tip (./scripts/register-commit.sh --role QA ...). NOTHING WAS CHANGED."
  fi
  if [ -n "$survivors" ]; then
    kit_refuse 1 mutant-survived \
      "Error: ${id} has surviving mutant(s) — each is a change to the code that nothing in the project's tests notices:" \
      "$(printf '%s' "$survivors" | sed 's/^/    /')" \
      ${wrong:+"       Also red for another reason than the boundary they name:" "$(printf '%s' "$wrong" | sed 's/^/    /')"} \
      "Next: Dev adds the test that fails on that change and passes on the real code, then the card is re-reviewed. QA: if a mutant is equivalent to the real code (the same behaviour), replace it with one that is not, or waive its AC with a reason; if QA cannot tell, write HUMAN_NEEDED for the AC (.claude/roles/qa.md). NOTHING WAS CHANGED."
  fi
  if [ -n "$wrong" ]; then
    kit_refuse 1 mutant-wrong-red \
      "Error: ${id} has mutant(s) that turn MUTANT_CMD red for a reason other than the boundary they name, so they prove nothing about it:" \
      "$(printf '%s' "$wrong" | sed 's/^/    /')" \
      "Next: QA reads each mutant's line above (its first new line naming a failure word, or its last line when none does): either its Expect: names the right assertion under other words (fix it), or the mutant dies for another reason (replace it). NOTHING WAS CHANGED."
  fi
  counts="$(printf '%s\n' $counts | sort | uniq -c | awk '{ printf "%s%s %s", (NR > 1 ? ", " : ""), $2, $1 }')"
  echo "MUTANT_CHECK: PASS — ${n_killed} killed (${counts:-none})${waived:+, waived ($waived)}; baseline ${base_s}s"
  return 0
}

# kit_mutant_static <card file> <card id> <repo> <trunk rev> — the static checks on the card's mutant files at <trunk rev> (dev/evidence/<card id>/mutants/): the format (header, AC
# binding, the patch's paths and size, `Expect:` not `?`) and the per-AC and per-card caps, read from the trunk's files and the card's own table. For the callers that must not run
# anything: the mover's move to qa_complete/, a slice's move, and the upgrade's open-card probe. A card with no mutant file prints nothing; with the lever off (no MUTANT_CMD on the
# trunk) it says the files are not read; otherwise one MUTANT_CHECK (static) line, or a refusal (mutant-unusable) naming each file and its reason. It never runs MUTANT_CMD, and it does
# not ask the coverage rule, which belongs to a landing that changes code.
kit_mutant_static() {
  local card="$1" id="$2" repo="$3" trunk="$4" tmp cfg cmd tg mdir bad n first
  mdir="dev/evidence/$id/mutants"
  first="$(git -C "$repo" ls-tree -r --name-only "$trunk" -- "$mdir/" 2>/dev/null | sed -n '1p')"
  [ -n "$first" ] || return 0
  tmp="$(mktemp -d "${TMPDIR:-/tmp}/mutant-static.XXXXXX" 2>/dev/null)" || kit_refuse 1 mutant-check-could-not-run \
    "Error: could not make a scratch directory for the static mutant check." \
    "Next: free disk space or make the temporary directory (TMPDIR) writable, then re-run the command that refused. NOTHING WAS CHANGED."
  cfg="$tmp/config.sh"; _mut_cfg "$repo" "$trunk" "$cfg"
  cmd="$(kit_declared_value "$cfg" MUTANT_CMD 2>/dev/null || true)"
  if [ -z "$cmd" ]; then
    echo "MUTANT_CHECK (static): did not run — ${mdir}/ holds mutant file(s) and MUTANT_CMD is not set in scripts/config.sh (the lever is off), so they are not read"
    rm -rf "$tmp"; return 0
  fi
  tg="$tmp/test.globs"; _mut_globs "$cfg" TEST_GLOBS > "$tg"
  git -C "$repo" -c core.quotePath=off ls-tree -r "$trunk" -- "$mdir/" 2>/dev/null | sed 's/^[0-7]* blob //' | LC_ALL=C sort > "$tmp/listing"
  ( _mut_static "$repo" "$trunk" "$tmp" "$tg" "$card" structure ) || true
  bad="$(cat "$tmp/bad" 2>/dev/null || true)"; n="$(cat "$tmp/ntotal" 2>/dev/null || echo 0)"
  rm -rf "$tmp"
  if [ -n "$bad" ]; then
    kit_refuse 1 mutant-unusable \
      "Error: ${id}'s mutants under ${mdir}/ at the trunk cannot be used:" \
      "$(printf '%s' "$bad" | sed 's/^/    /')" \
      "Next: QA fixes each file named above on the trunk (./scripts/register-commit.sh --role QA --message \"<what changed>\" <paths>); the format is in dev/evidence/README.md. Then run the move again. NOTHING WAS CHANGED."
  fi
  echo "MUTANT_CHECK (static): ${n} mutant file(s) read, none run"
  return 0
}

# kit_mutant_staged <repo> — the format of every mutant file STAGED in <repo> (dev/evidence/<card>/mutants/*.patch, added or modified), read from the index, for the pre-commit hook:
# the checks that need the file alone (the AC binding, the caps and the coverage need the card and are the move's and the landing's). Prints `  <file>: <reason>` lines and returns
# 1 when any file is faulty; nothing staged, or MUTANT_CMD undeclared on HEAD, is 0 and silent. It runs nothing. The names are read with -z, so a path of non-ASCII characters is the path on disk.
kit_mutant_staged() {
  local repo="$1" tmp cfg tg path p names=""
  while IFS= read -r -d '' path; do
    names="${names:+$names
}$path"
  done < <(git -C "$repo" diff --cached --name-only -z --no-renames --diff-filter=AM -- 'dev/evidence/*/mutants/*.patch' 2>/dev/null || true)
  [ -n "$names" ] || return 0
  tmp="$(mktemp -d "${TMPDIR:-/tmp}/mutant-staged.XXXXXX" 2>/dev/null)" || return 70   # return-class: internal
  cfg="$tmp/config.sh"; _mut_cfg "$repo" HEAD "$cfg"
  if [ -z "$(kit_declared_value "$cfg" MUTANT_CMD 2>/dev/null || true)" ]; then rm -rf "$tmp"; return 0; fi
  tg="$tmp/test.globs"; _mut_globs "$cfg" TEST_GLOBS > "$tg"; : > "$tmp/bad"
  while IFS= read -r path; do
    [ -n "$path" ] || continue
    p="$tmp/m-$(printf '%s' "${path##*/}" | tr -c 'A-Za-z0-9._-' '_')"
    git -C "$repo" show ":$path" > "$p" 2>/dev/null || { printf '  %s: could not be read from the index\n' "${path##*/}" >> "$tmp/bad"; continue; }
    ( GIT_CEILING_DIRECTORIES="$tmp"; export GIT_CEILING_DIRECTORIES; _mut_check_patch "$repo" "$p" "${path##*/}" - "$tg"; printf '%s' "$_MUT_PROB" >> "$tmp/bad" ) || true
  done <<MUT_STAGED_EOF
$names
MUT_STAGED_EOF
  if [ -s "$tmp/bad" ]; then cat "$tmp/bad"; rm -rf "$tmp"; return 1; fi   # return-class: predicate
  rm -rf "$tmp"
  return 0
}

# kit_mutant_branch <repo> <remote trunk ref> <card id> [<branch name>] — the full sha of the branch the card names (or <branch name>, when given), from the
# trunk's copy of the card: what a landing resolves under its lock, resolved here before it. Prints nothing when the card or the branch cannot be found.
kit_mutant_branch() {
  local repo="$1" trunk="$2" id="$3" br="${4:-}" t rel
  if [ -z "$br" ]; then
    rel="$(git -C "$repo" -c core.quotePath=off ls-tree --name-only "$trunk" progress/dev_complete/ 2>/dev/null | sed -n "s|^progress/dev_complete/\\(${id}-.*\\.md\\)\$|progress/dev_complete/\\1|p" | sed -n '1p')"
    [ -n "$rel" ] || return 0
    t="$(mktemp "${TMPDIR:-/tmp}/finish-pr-card.XXXXXX" 2>/dev/null)" || return 0
    git -C "$repo" show "$trunk:$rel" > "$t" 2>/dev/null || true
    br="$(kit_card_field "$t" branch 2>/dev/null || true)"
    rm -f "$t"
  fi
  [ -n "$br" ] || return 0
  git -C "$repo" rev-parse --verify --quiet "refs/heads/${br}^{commit}" 2>/dev/null || true
}
