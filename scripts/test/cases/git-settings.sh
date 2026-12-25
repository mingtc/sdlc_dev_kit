# KIT-CLASS: KIT — self-test cases: a person's git settings change nothing the kit reads. See process/EXTRACTION.md.
# Git prints what the person's settings ask for: colour codes, a signature line, another program's diff. A reader of the plain form then
# finds nothing, or a wrong thing. The one `git` in scripts/lib/refuse.sh sets back the settings that mislead a reader.

# _gs_all <repo> — every setting that misleads a reader, and some that must not, in the repository's own config. Signing is sign_commits_in's.
_gs_all() {
  local kv
  for kv in color.ui=always color.diff=always color.grep=always log.showSignature=true log.showRoot=false log.follow=true \
    status.showUntrackedFiles=no diff.interHunkContext=50 diff.noprefix=true diff.renames=copies column.ui=always \
    status.short=true status.branch=true log.decorate=full log.date=relative grep.lineNumber=true; do
    git -C "$1" config "${kv%%=*}" "${kv#*=}"
  done
  printf '#!/bin/sh\necho another program\n' > "$SB_TMP/extdiff"; chmod +x "$SB_TMP/extdiff"
  git -C "$1" config diff.external "$SB_TMP/extdiff"
  printf '* -diff\n' >> "$1/.git/info/attributes"
}
_gs_brief() { printf '%s' "$1" | grep -v '^ *$' | tail -"${2:-6}" | tr '\n' '|' | cut -c1-500; }

# =============================================================================
# CASE — EACH SETTING THE ONE git SETS BACK MISLEADS A READER WHEN IT IS LEFT OUT, AND NO OTHER IS SET BACK.
#   For each key: (a) the reader answers under the adverse value as it does with none; (b) with that one key cut out of the function it
#   answers something else (for log.follow, only on a git that aborts on it); (c) the function sets back exactly the keys read here;
#   (d) what `-c` does not reach (a diff program, an attribute, a wider hunk) changes nothing the register's reader answers.
# =============================================================================
_gs_reader() {  # <key> — one real reader's answer
  local reg=requirements/DECISIONS.md
  case "$1" in
    color.diff)         _gs_lib 'kit_decisions_touched_by_diff . HEAD~1 HEAD requirements/DECISIONS.md "### "' ;;
    color.grep)         cb_run | sed -n '/REPLACE: still scaffolding/s/  ⚠.*//p' ;;
    log.showSignature)  _gs_lib "kit_landed_squash . HEAD $SB_PREFIX-701 progress/todo/$SB_PREFIX-701-one.md" ;;
    log.showRoot)       _gs_lib 'kit_drift_window . HEAD 20; echo "epoch $KIT_DW_EPOCH"' ;;
    log.follow)         _gs_lib 'git log --no-renames --diff-filter=AD --name-status --format=%H HEAD -- ":(glob)**/todo/*.md"' ;;
    status.showUntrackedFiles) _gs_lib 'kit_prd_pin . PRD-001' ;;
    push.followTags)    rm -rf "$SB_TMP/tags.git"; git init -q --bare "$SB_TMP/tags.git"; _gs_lib "git push -q '$SB_TMP/tags.git' HEAD:refs/heads/x"; echo "tags: $(git --git-dir "$SB_TMP/tags.git" tag)" ;;
  esac
}
_gs_lib() { ( cd "$SB_WORK" && bash -c '. scripts/lib/refuse.sh; for l in decision-register branch-rev drift-window card-field card-head; do . "scripts/lib/$l.sh"; done; eval "$1"' _ "$1" ) 2>&1; }
case_each_git_setting_the_one_git_sets_back_misleads_a_reader_when_left_out() {
  cf_reset
  local L="each setting the kit's one git sets back leaves a real reader's answer as it is without the setting, changes that answer when it is cut out of the function, no key is set back that no reader here needs, and a diff program, an attribute or a wider hunk does not change which register entries a branch is read as editing"
  make_sandbox
  local lib="$SB_WORK/scripts/lib/refuse.sh" row key bad plain with cut held="$SB_TMP/refuse.held" note="" keys=""
  _forks_seed_register "$SB_WORK/requirements/DECISIONS.md"
  printf '\n### D-02\n\n**Ruling.** Untouched.\n\n' >> "$SB_WORK/requirements/DECISIONS.md"
  seed_scaffolding_tree
  printf '\n%s on 2026-01-01 — prefix XYZ, trunk %s.\n' "$KIT_STAMP_MARK" "$SB_TRUNK" >> "$SB_WORK/scripts/config.sh"
  seed_issue todo "$SB_PREFIX-701" one chore "A card"
  sign_commits_in "$SB_WORK" || note=" (log.showSignature is not read: this machine cannot sign a commit)"
  publish_sandbox
  sbcommit -q --allow-empty -m "[QA] $SB_PREFIX-701: one (squash-merge feature/$SB_PREFIX-701-one)" >/dev/null 2>&1
  perl -pi -e 's/Old text/New text/' "$SB_WORK/requirements/DECISIONS.md"
  printf '### D-03\n\n**Ruling.** Another.\n' >> "$SB_WORK/requirements/DECISIONS.md"
  git -C "$SB_WORK" add requirements; sbcommit -q -m "[PM] D-01 and D-03" >/dev/null 2>&1
  printf '# PRD-001\n' > "$SB_WORK/requirements/PRD-001-x.md"
  git -C "$SB_WORK" -c tag.gpgSign=false tag -a mine-alone -m "a tag nobody published"
  cp "$lib" "$held"
  for row in color.diff=always color.grep=always log.showSignature=true log.showRoot=false log.follow=true status.showUntrackedFiles=no push.followTags=true; do
    key="${row%%=*}"; bad="${row#*=}"; keys="$keys $key"
    [ -z "$note" ] || [ "$key" != log.showSignature ] || continue
    plain="$(_gs_reader "$key")"
    case "$key:$plain" in *:|"log.showRoot:epoch ") _fixture_die "${FUNCNAME[0]}: the reader for $key answers nothing on the plain repository, so no setting could mislead it" ;; esac
    git -C "$SB_WORK" config "$key" "$bad"
    with="$(_gs_reader "$key")"
    [ "$with" = "$plain" ] || cf "(a) under $row the reader answers [$(_gs_brief "$with" 3)], and without it [$(_gs_brief "$plain" 3)]"
    if grep -F -- " $key=" "$held" >/dev/null; then
      K="$key" perl -pi -e 's/ -c \Q$ENV{K}\E=\S+//' "$lib"
      cmp -s "$lib" "$held" && _fixture_die "${FUNCNAME[0]}: $key was not cut out of the function"
      cut="$(_gs_reader "$key")"
      cp "$held" "$lib"
      if [ "$cut" = "$plain" ]; then
        if [ "$key" = log.follow ] && git -C "$SB_WORK" log --name-status --format=%H HEAD -- ':(glob)**/todo/*.md' >/dev/null 2>&1; then
          note="$note (this git does not abort on log.follow, so its row has no counterpart here)"
        else cf "(b) with $key cut out of the function the reader still answers as on the plain repository"; fi
      fi
    fi
    git -C "$SB_WORK" config --unset "$key"
  done
  # (d) what no setting of the function reaches, the register's diff turns off in its own call
  printf '#!/bin/sh\necho same\n' > "$SB_TMP/same"; chmod +x "$SB_TMP/same"
  plain="$(_gs_reader color.diff)"
  [ "$plain" = "D-01"$'\n'"D-03" ] || _fixture_die "${FUNCNAME[0]}: the register's reader names [$plain] on the plain repository"
  for row in diff.external="$SB_TMP/same" diff.interHunkContext=50 diff.tc.textconv="$SB_TMP/same" "* -diff" GIT_DIFF_OPTS=-u20 GIT_EXTERNAL_DIFF="$SB_TMP/same"; do
    rm -f "$SB_WORK/.git/info/attributes"
    case "$row" in
      GIT_*)   with="$(export "$row"; _gs_reader color.diff)" ;;
      "* "*)   printf '%s\n' "$row" > "$SB_WORK/.git/info/attributes"; with="$(_gs_reader color.diff)" ;;
      *)       [ "${row#diff.tc}" = "$row" ] || printf '* diff=tc\n' > "$SB_WORK/.git/info/attributes"
               git -C "$SB_WORK" config "${row%%=*}" "${row#*=}"; with="$(_gs_reader color.diff)"; git -C "$SB_WORK" config --unset "${row%%=*}" ;;
    esac
    [ "$with" = "$plain" ] || cf "(d) under ${row##*/} the register's reader names [$(_gs_brief "$with" 3)], and D-01 and D-03 were edited"
  done
  for key in $(sed -n '/^git() {/,/^}/p' "$held" | grep -oE -- '-c [A-Za-z.]+=' | sed 's/^-c //; s/=$//'); do
    case " $keys " in *" $key "*) : ;; *) cf "(c) the function sets back $key, and no reader here is shown to need it" ;; esac
  done
  finish "$L$note"
  teardown
}

# =============================================================================
# CASE — THE MAIN PATH UNDER EVERY SETTING AT ONCE. One project whose person signs, has colour always on, an external diff program,
# files marked `-diff` and untracked files hidden.
#   (a) a card is registered and the checkout fast-forwards over it; (b) the hand-off is refused for the ruling the card does not name, and
#   (c) taken once it names it; (d) QA's verdict is registered; (e) another card's ruling, made while this one waited, is not held against
#   it, and the landing goes through; (f) a branch stacked on a squash-landed one is refused; (g) the report names the file still to be
#   replaced, and no commit without a role; (h) the release dry run refuses on a stray untracked file and has no drift to refuse on.
# =============================================================================
_gs_reg() { ( cd "$SB_WORK" && ./scripts/register-commit.sh --role "$1" --message "$2" "$3" 2>&1 && git pull -q --ff-only 2>&1 ); }   # <role> <message> <path>
_gs_move() { ( cd "$SB_WORK" && env -u MSG_OK ./scripts/move-issue.sh "$1" "$2" --role Dev --note "$3" 2>&1 ); }
_gs_land() { ( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec" ./scripts/finish-pr.sh "$1" 2>&1 ); }
_gs_verdict() {  # <id> <slug> — QA's own edit of the verdict, registered; a second later than the code it judges
  sleep 1
  perl -pi -e 's/assertions removed: none/assertions removed: none, read by QA/' "$SB_WORK/progress/dev_complete/$1-$2.md"
  _gs_reg QA "$1: verdict" "progress/dev_complete/$1-$2.md"
}
case_the_main_path_reads_the_same_under_every_git_setting() {
  cf_reset
  local a="$SB_PREFIX-711" b="$SB_PREFIX-712" out rc signed="with signed commits" rel
  make_sandbox
  _forks_seed_register "$SB_WORK/requirements/DECISIONS.md"
  seed_scaffolding_tree
  printf '\n%s on 2026-01-01 — prefix XYZ, trunk %s.\n' "$KIT_STAMP_MARK" "$SB_TRUNK" >> "$SB_WORK/scripts/config.sh"
  ! has_release || seed_release_files 1.1.0
  sign_commits_in "$SB_WORK" || signed="unsigned, since this machine cannot sign a commit"
  # the commit that brings the hook in is the repository's first, and has no role: it is before the rule, so no finding
  git -C "$SB_WORK" add -A; sbcommit -q -m "the project, adopted" >/dev/null 2>&1
  publish_sandbox
  git -C "$SB_WORK" push -q -u origin "$SB_TRUNK" >/dev/null 2>&1
  _gs_all "$SB_WORK"

  seed_issue todo "$a" one chore "The main path" "feature/$a-one"
  out="$(_gs_reg PM "$a: mint" "progress/todo/$a-one.md")"; rc=$?
  [ "$rc" -eq 0 ] || cf "(a) the card was not registered, or the checkout does not fast-forward over it: $(_gs_brief "$out")"
  out="$(_gs_move "$a" in_progress start)"; rc=$?
  [ "$rc" -eq 0 ] || cf "(a) the card was not taken up: $(_gs_brief "$out")"
  git -C "$SB_WORK" pull -q --ff-only >/dev/null 2>&1 || cf "(a) the checkout does not fast-forward over the move"

  git -C "$SB_WORK" switch -q -c "feature/$a-one"
  echo one > "$SB_WORK/one.txt"
  printf '\n### D-02\n\n**Ruling.** [cross-cutting] Totals are rounded down.\n\n**Why.** Cents are not shown.\n\n**Provenance.** the owner; %s\n' "$a" >> "$SB_WORK/requirements/DECISIONS.md"
  git -C "$SB_WORK" add one.txt requirements; sbcommit -q -m "[Dev] $a: work" >/dev/null 2>&1
  git -C "$SB_WORK" push -q -u origin "feature/$a-one" >/dev/null 2>&1; git -C "$SB_WORK" switch -q "$SB_TRUNK"
  out="$(_gs_move "$a" dev_complete done)"; rc=$?
  [ "$rc" -ne 0 ] || cf "(b) a branch that adds D-02 was handed off by a card whose forks: line does not name it"
  case "$out" in *D-02*) : ;; *) cf "(b) the refusal does not name D-02: $(_gs_brief "$out")" ;; esac
  rel="progress/in_progress/$a-one.md"
  if [ "$rc" -ne 0 ]; then
    perl -pi -e 's/^forks: none$/forks: [D-02]/' "$SB_WORK/$rel"
    out="$(_gs_reg Dev "$a: names its ruling" "$rel")" || cf "(c) the card's forks: line was not registered: $(_gs_brief "$out")"
    out="$(_gs_move "$a" dev_complete done)" || cf "(c) the hand-off was refused although the card names the ruling: $(_gs_brief "$out")"
  fi
  git -C "$SB_WORK" pull -q --ff-only >/dev/null 2>&1
  out="$(_gs_verdict "$a" one)" || cf "(d) QA's verdict was not registered: $(_gs_brief "$out")"
  perl -0 -pi -e 's/(\*\*Ruling\.\*\* Old text\.\n)/$1\n### D-03\n\n**Ruling.** [cross-cutting] Another card decides this.\n\n**Why.** It does.\n\n**Provenance.** the owner; '"$b"'\n/' "$SB_WORK/requirements/DECISIONS.md"
  out="$(_gs_reg PM "$b: a ruling of its own" requirements/DECISIONS.md)" || cf "(e) the other card's ruling was not registered: $(_gs_brief "$out")"
  out="$(_gs_land "$a")"; rc=$?
  [ "$rc" -eq 0 ] || cf "(e) the landing exited $rc: $(_gs_brief "$out")"
  origin_has_path "progress/qa_complete/$a-one.md" && origin_has_path one.txt || cf "(e) the card and its work are not on the trunk"
  git -C "$SB_WORK" pull -q --ff-only >/dev/null 2>&1

  # (f) its base was landed as a squash, so the branch still carries the base's own commit
  seed_issue dev_complete "$b" two chore "Stacked" "feature/$b-two"
  out="$(_gs_reg PM "$b: mint" "progress/dev_complete/$b-two.md")" || cf "(f) the stacked card was not registered: $(_gs_brief "$out")"
  git -C "$SB_WORK" switch -q -c feature/base; printf 'base\n' > "$SB_WORK/base.txt"; git -C "$SB_WORK" add base.txt; sbcommit -q -m "[Dev] the base" >/dev/null 2>&1
  git -C "$SB_WORK" switch -q -c "feature/$b-two"; echo two > "$SB_WORK/two.txt"; git -C "$SB_WORK" add two.txt; sbcommit -q -m "[Dev] $b: work" >/dev/null 2>&1
  git -C "$SB_WORK" push -q -u origin "feature/$b-two" >/dev/null 2>&1; git -C "$SB_WORK" switch -q "$SB_TRUNK"
  git -C "$SB_WORK" merge -q --squash feature/base >/dev/null 2>&1; sbcommit -q -m "[QA] the base, squashed" >/dev/null 2>&1
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1; git -C "$SB_WORK" branch -qD feature/base
  _gs_verdict "$b" two >/dev/null
  out="$(_gs_land "$b")"; rc=$?
  [ "$rc" -ne 0 ] || cf "(f) a branch that still carries a commit of its squash-landed base was landed"
  case "$out" in *Error*) : ;; *) cf "(f) the landing ended $rc and gave no reason: $(_gs_brief "$out")" ;; esac

  out="$(cb_run)"
  printf '%s\n' "$out" | grep 'REPLACE: still scaffolding' | grep -F AGENTS.md >/dev/null || cf "(g) the report does not name AGENTS.md as still to be replaced: $(printf '%s\n' "$out" | grep -m1 REPLACE)"
  printf '%s\n' "$out" | grep -F 'lacks a [Role] prefix' >/dev/null && cf "(g) the report calls a commit untagged: $(printf '%s\n' "$out" | grep -m1 -F 'lacks a [Role] prefix')"
  if has_release; then
    echo stray > "$SB_WORK/stray.txt"
    out="$( cd "$SB_WORK" && ./scripts/release.sh 1.1.0 --dry-run 2>&1 )"
    case "$out" in *"working tree is not clean"*) : ;; *) cf "(h) a stray untracked file did not stop the release dry run: $(_gs_brief "$out")" ;; esac
    rm "$SB_WORK/stray.txt"
    out="$( cd "$SB_WORK" && ./scripts/release.sh 1.1.0 --dry-run 2>&1 )"
    case "$out" in *"board drift"*|*"working tree is not clean"*) cf "(h) the release dry run refuses over a clean tree and board: $(_gs_brief "$out")" ;; esac
  fi
  finish "the main path under every git setting at once ($signed): a card is registered, refused at the hand-off for a ruling it does not name, handed off, judged and landed; a stacked branch is refused; the report and the release dry run read as they do without the settings"
  teardown
}

# =============================================================================
# CASE — EACH PATCH THE KIT READS IS THE SAME UNDER WHAT `-c` DOES NOT REACH: a diff program, files marked `-diff`, a converter (textconv).
#   (a) finish-pr.sh refuses a branch stacked on a squashed base, the trunk having changed another line of the same file; (b) a board op knows
#   its own commit after a rebase; (c) a stranded board move is read back into its command; (d) the report finds an answer's commit and the
#   ruling that cites it; (e) --approve-shipped shows the change it asks about. (f) a branch's code change is the same one
#   over a trunk that changed a line near by, also with GIT_DIFF_OPTS set. CONTROL: each is read once with none of them.
# =============================================================================
_gs_way() {  # <none|program|unmarked|converter>
  printf '#!/bin/sh\necho same\n' > "$SB_TMP/same"; chmod +x "$SB_TMP/same"
  git -C "$SB_WORK" config --unset diff.external; git -C "$SB_WORK" config --unset diff.tc.textconv; : > "$SB_WORK/.git/info/attributes"
  case "$1" in
    program)   git -C "$SB_WORK" config diff.external "$SB_TMP/same" ;;
    unmarked)  printf '* -diff\n' > "$SB_WORK/.git/info/attributes" ;;
    converter) printf '* diff=tc\n' > "$SB_WORK/.git/info/attributes"; git -C "$SB_WORK" config diff.tc.textconv "$SB_TMP/same" ;;
  esac
}
case_each_patch_the_kit_reads_is_the_same_under_a_diff_program_an_attribute_or_a_converter() {
  cf_reset
  local b="$SB_PREFIX-731" m="$SB_PREFIX-732" q="dev/questions/2026-10-01T000000Z-PM-ask.md" man="release/shipped.sha256" way out rc mine twin orig move
  make_sandbox
  _ask_fill_pm "$SB_WORK"
  mkdir -p "$SB_WORK/dev/questions" "$SB_WORK/odd"; seq 1 60 > "$SB_WORK/lines.txt"; printf 'first line\n' > "$SB_WORK/odd/f.md"
  _forks_seed_register "$SB_WORK/requirements/DECISIONS.md"
  ! has_release || seed_release_files 1.1.0
  seed_issue dev_complete "$b" two chore "Stacked" "feature/$b-two"
  seed_issue todo "$m" mv chore "Moved"
  printf '# Question\n\n**Asked by:** PM\n**Parks card:** %s\n\n**Question:** Old style?\n\n**Default:** Yes.\n\n**To answer:** add a block at the end.\n' "$m" > "$SB_WORK/$q"
  publish_sandbox
  # (d) answered in one commit, cited in the next
  printf '\n**Answer (2026-10-02, <owner>):** No.\n' >> "$SB_WORK/$q"; git -C "$SB_WORK" add -A; sbcommit -q -m "[PM] answered" >/dev/null 2>&1; publish_sandbox
  cb_run | grep -F "$q" | grep -F 'does not cite it since the answer' >/dev/null || _fixture_die "${FUNCNAME[0]}: an answer nobody cites is not reported"
  printf '\n### D-02\n\n**Ruling.** No.\n\n**Provenance.** the owner; `%s`\n' "$q" >> "$SB_WORK/requirements/DECISIONS.md"
  # (e) approved, then changed
  if has_release; then
    ( cd "$SB_WORK" && ./scripts/release.sh --approve-shipped >/dev/null 2>&1 ) || true
    grep -E '^#|^[0-9a-f]+  odd/f\.md$' "$SB_WORK/$man" > "$SB_TMP/man" && cp "$SB_TMP/man" "$SB_WORK/$man" || _fixture_die "${FUNCNAME[0]}: no draft manifest was written"
    rel_set 'SHIP_MANIFEST=""' "SHIP_MANIFEST=\"$man\""; printf 'second line\n' >> "$SB_WORK/odd/f.md"
  fi
  git -C "$SB_WORK" add -A; sbcommit -q -m "[PM] the ruling, and a shipped file" >/dev/null 2>&1; publish_sandbox
  # (c) a real board move
  ( cd "$SB_WORK" && ./scripts/move-issue.sh "$m" in_progress --role Dev --note start ) >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: the move failed"
  git -C "$SB_WORK" pull -q --ff-only >/dev/null 2>&1; move="$(git -C "$SB_WORK" rev-parse HEAD)"
  # (a) the base changes line 3, the trunk line 50, and the base is landed as a squash
  orig="$(git -C "$SB_WORK" rev-parse HEAD)"
  git -C "$SB_WORK" switch -q -c feature/base; perl -pi -e 's/^3$/three/' "$SB_WORK/lines.txt"; git -C "$SB_WORK" add -A; sbcommit -q -m "[Dev] the base" >/dev/null 2>&1; mine="$(git -C "$SB_WORK" rev-parse HEAD)"
  git -C "$SB_WORK" switch -q -c "feature/$b-two"; echo two > "$SB_WORK/two.txt"; git -C "$SB_WORK" add two.txt; sbcommit -q -m "[Dev] $b: work" >/dev/null 2>&1
  git -C "$SB_WORK" push -q -u origin "feature/$b-two" >/dev/null 2>&1; git -C "$SB_WORK" switch -q "$SB_TRUNK"
  perl -pi -e 's/^50$/fifty/' "$SB_WORK/lines.txt"; git -C "$SB_WORK" add -A; sbcommit -q -m "[Dev] another line" >/dev/null 2>&1
  git -C "$SB_WORK" merge -q --squash feature/base >/dev/null 2>&1; sbcommit -q -m "[QA] the base, squashed" >/dev/null 2>&1; twin="$(git -C "$SB_WORK" rev-parse HEAD)"
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1; git -C "$SB_WORK" branch -qD feature/base
  _gs_verdict "$b" two >/dev/null
  # (b) the op's commit is <mine>; the rebase that is open started from its twin on the moved trunk
  mkdir -p "$SB_TMP/gd/rebase-merge"; printf '%s\n' "$twin" > "$SB_TMP/gd/rebase-merge/orig-head"
  for way in none program unmarked converter; do
    _gs_way "$way" 2>/dev/null
    out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec" ./scripts/finish-pr.sh "$b" --dry-run 2>&1 )"; rc=$?
    { [ "$rc" -ne 0 ] && _has_text "$out" 'squash'; } || cf "(a, $way) a branch that still carries its squash-landed base is not refused (rc=$rc): $(_gs_brief "$out" 3)"
    ( cd "$SB_WORK"; . scripts/lib/kanban-worktree.sh >/dev/null 2>&1; set +e; KWT="$SB_WORK" KWT_UNPUSHED="$mine"; kwt__rebase_is_ours "$SB_TMP/gd" ) || cf "(b, $way) an op does not know its own commit once it is rebased"
    out="$( cd "$SB_WORK"; . scripts/lib/kanban-worktree.sh >/dev/null 2>&1; set +e; KWT="$SB_WORK"; kwt__replay_line "$move" )"
    [ "$out" = "./scripts/move-issue.sh $m in_progress --role Dev --note 'start'" ] || cf "(c, $way) the move is read back as [$out]"
    out="$(cb_run | grep -F "$q")"
    case "$out" in *'does not cite it'*) cf "(d, $way) an answer the register cites is reported as not cited: $out" ;; esac
    ! has_release || {
      out="$( cp "$SB_WORK/$man" "$SB_TMP/man.now"; cd "$SB_WORK" && ./scripts/release.sh --approve-shipped 2>&1; cp "$SB_TMP/man.now" "$SB_WORK/$man" )"
      { _has_text "$out" '+second line' && _has_text "$out" 'The diffs are above'; } || cf "(e, $way) a change to a shipped file is not shown: $(_gs_brief "$out")"
    }
  done
  # (e) a change git shows as binary is not said to be shown, and none of its bytes is printed
  if has_release; then
    _gs_way none 2>/dev/null; printf 'a\000b\n' >> "$SB_WORK/odd/f.md"
    out="$( cp "$SB_WORK/$man" "$SB_TMP/man.now"; cd "$SB_WORK" && ./scripts/release.sh --approve-shipped 2>&1 | tr '\000' '@'; cp "$SB_TMP/man.now" "$SB_WORK/$man" )"
    { _has_text "$out" 'Binary files' && _has_text "$out" 'No diff could be shown for 1' && ! _has_text "$out" 'The diffs are above' && ! _has_text "$out" 'a@b'; } || cf "(e) a binary change is said to be shown, or its bytes are printed: $(_gs_brief "$out")"
    git -C "$SB_WORK" checkout -q -- odd/f.md
  fi
  # (f) the verdict's code-change reader, whose git `xargs` starts: the branch's line 3 is the same change on the trunk that moved line 8
  git -C "$SB_WORK" switch -q -c moved "$orig"; perl -pi -e 's/^8$/eight/' "$SB_WORK/lines.txt"; git -C "$SB_WORK" add -A; sbcommit -q -m "[Dev] near by" >/dev/null 2>&1; twin="$(git -C "$SB_WORK" rev-parse HEAD)"
  git -C "$SB_WORK" cherry-pick "$mine" >/dev/null 2>&1; way="$(git -C "$SB_WORK" rev-parse HEAD)"
  [ "$way" != "$twin" ] || _fixture_die "${FUNCNAME[0]}: the change was not carried over"
  for rc in "" -u20; do
    out="$( cd "$SB_WORK"; . scripts/lib/refuse.sh; . scripts/lib/qa-gate.sh >/dev/null 2>&1; set +e; _vcc_globs=('*.txt'); export GIT_DIFF_OPTS="$rc"
      [ "$(_vcc_change . "$twin" "$mine" "$way")" = "$(_vcc_change . "$twin" "$way" "$mine")" ] && echo same )"
    [ "$out" = same ] || cf "(f, GIT_DIFF_OPTS=$rc) a change carried over a trunk that changed a line near by reads as another change"
  done
  # (c) a commit that also removes a line, or adds a second one, blank or not, is no board move
  for way in 's/^branch:.*\n//m; s/\z/- 2026-01-01 [Dev] NOTE: start\n/' 's/\z/- 2026-01-01 [Dev] NOTE: start\n- 2026-01-01 [Dev] NOTE: start\n/' 's/\z/- 2026-01-01 [Dev] NOTE: start\n\n/'; do
    git -C "$SB_WORK" reset -q --hard "$orig"; perl -0 -pi -e "$way" "$SB_WORK/progress/in_progress/$m-mv.md"; git -C "$SB_WORK" add -A; sbcommit -q -m "[Dev] $m NOTE: start" >/dev/null 2>&1
    out="$( cd "$SB_WORK"; . scripts/lib/kanban-worktree.sh >/dev/null 2>&1; set +e; KWT="$SB_WORK"; kwt__replay_line HEAD )" && cf "(c) a commit that is more than one added line is read as a board move: $out"
  done
  finish "under a diff program, files marked -diff or a converter, a stacked branch is refused, an op knows its rebased commit, a board move is read back, a cited answer is not reported and a shipped file's change is shown, as with none of them; GIT_DIFF_OPTS does not make a carried-over change another one"
  teardown
}

# =============================================================================
# CASE — TWO DIFFERENT CHANGES ARE NEVER READ AS ONE LANDING, with no git setting at all. `git patch-id` alone takes these pairs for one change:
# it stops at a NUL and leaves out blanks and line numbers. A branch read as landed is one the refusal says to delete.
#   Files: UTF-16; a small binary; a NUL byte against byte 1; an indent of two against six; a text file marked `-diff`; the same line added
#   at another place. (a) the trunk holds the other change: the landing is refused as a conflict, or lands, never "already landed", and the
#   branch is kept; (b) the trunk moved on and then took the branch's own change: "already landed"; (c) a board op does not take the other
#   change for its own rebased commit, and takes its own.
# =============================================================================
_gs_file() {  # <kind> <base|mine|theirs> — the file's bytes
  local n=0 i
  case "$1:$2" in
    utf16:base) seq 1 60 ;; utf16:mine) seq 1 60 | sed 's/^10$/mine/' ;; utf16:*) seq 1 60 | sed 's/^40$/theirs/' ;;
    binary:base) printf 'P\000NG\000a\n\000q' ;; binary:mine) printf 'P\000NG\000b\n\000q' ;; binary:*) printf 'P\000NG\000c\n\000q' ;;
    zero:base) printf 'xy\n' ;; zero:mine) printf 'x\000y\n' ;; zero:*) printf 'x\001y\n' ;;
    blank:base) seq 1 60 ;; blank:mine) seq 1 60 | sed 's/^10$/  10/' ;; blank:*) seq 1 60 | sed 's/^10$/      10/' ;;
    marked:base) seq 1 60 ;; marked:mine) seq 1 60 | sed 's/^10$/mine/' ;; marked:*) seq 1 60 | sed 's/^10$/theirs/' ;;
    place:*) case "$2" in mine) n=2 ;; theirs) n=6 ;; esac
      for i in 1 2 3 4 5 6 7 8; do printf 'a\nb\nc\n'; [ "$i" != "$n" ] || echo new; printf 'd\ne\nf\n'; done ;;
  esac | if [ "$1" = utf16 ]; then perl -0777 -pe 's/(.)/$1\0/sg'; else cat; fi
}
case_two_different_changes_are_never_read_as_one_landing() {
  cf_reset
  local kinds="utf16 binary zero blank marked place" k id n=740 base out rc mine rival own
  make_sandbox
  mkdir -p "$SB_WORK/odd"; printf 'odd/marked -diff\n' >> "$SB_WORK/.gitattributes"
  for k in $kinds; do n=$((n + 1)); _gs_file "$k" base > "$SB_WORK/odd/$k"; seed_issue dev_complete "$SB_PREFIX-$n" "$k" chore "One of two: $k" "feature/$SB_PREFIX-$n-$k"; done
  publish_sandbox; base="$(git -C "$SB_WORK" rev-parse HEAD)"; n=740
  for k in $kinds; do
    n=$((n + 1)); id="$SB_PREFIX-$n"
    git -C "$SB_WORK" switch -q -c "feature/$id-$k"; _gs_file "$k" mine > "$SB_WORK/odd/$k"; git -C "$SB_WORK" add -A
    before_the_verdict sbcommit -q -m "[Dev] $id: mine" >/dev/null 2>&1; git -C "$SB_WORK" update-ref "refs/keep/$k" HEAD; git -C "$SB_WORK" push -q -u origin "feature/$id-$k" >/dev/null 2>&1; git -C "$SB_WORK" switch -q "$SB_TRUNK"
  done
  # (a) the other change of each pair, on the trunk
  for k in $kinds; do _gs_file "$k" theirs > "$SB_WORK/odd/$k"; git -C "$SB_WORK" add -A; sbcommit -q -m "[Dev] theirs: $k" >/dev/null 2>&1; done
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1; n=740
  for k in $kinds; do
    n=$((n + 1)); id="$SB_PREFIX-$n"; mine="$(git -C "$SB_WORK" rev-parse "feature/$id-$k")"
    rival="$(git -C "$SB_WORK" log --format=%H --grep="theirs: $k\$" -1 "$SB_TRUNK")"; mkdir -p "$SB_TMP/gd/rebase-merge"; printf '%s\n' "$rival" > "$SB_TMP/gd/rebase-merge/orig-head"
    ( cd "$SB_WORK"; . scripts/lib/kanban-worktree.sh >/dev/null 2>&1; set +e; KWT="$SB_WORK" KWT_UNPUSHED="$mine"; kwt__rebase_is_ours "$SB_TMP/gd" ) && cf "(c, $k) a board op takes another change for its own rebased commit"
    [ "$k" != utf16 ] || [ "$( cd "$SB_WORK"; . scripts/lib/kanban-worktree.sh >/dev/null 2>&1; set +e; for rc in "$mine" "$rival"; do kwt_patch_id . "$rc^" "$rc"; done | uniq | wc -l )" -eq 2 ] || cf "(a, utf16) the first look already takes the two for one"
    out="$(_gs_land "$id")"; rc=$?
    _has_text "$out" 'has already landed on' && cf "(a, $k) another change is read as this branch's landing: $(_gs_brief "$out" 14)"
    if [ "$k" = place ]; then
      { [ "$rc" -eq 0 ] && [ "$(git --git-dir "$SB_ORIGIN" show "$SB_TRUNK:odd/place" | grep -c new)" = 2 ]; } || cf "(a, place) the same line at another place did not land beside the first (rc=$rc): $(_gs_brief "$out" 4)"
    else
      { [ "$rc" -eq 1 ] && _has_text "$out" 'hit conflicts'; } || cf "(a, $k) two changes to one place are not refused as a conflict (rc=$rc): $(_gs_brief "$out" 4)"
      [ "$(git --git-dir "$SB_ORIGIN" rev-parse --verify -q "refs/heads/feature/$id-$k")" = "$mine" ] || cf "(a, $k) the branch is gone from the remote"
    fi
  done
  # (b) the trunk again as it was, moved on, and each branch's own change squashed onto it
  git -C "$SB_WORK" fetch -q origin; git -C "$SB_WORK" switch -q "$SB_TRUNK" 2>/dev/null; git -C "$SB_WORK" reset -q --hard "$base"
  for k in blank marked place; do { echo top; echo top; cat "$SB_WORK/odd/$k"; } > "$SB_TMP/f"; cat "$SB_TMP/f" > "$SB_WORK/odd/$k"; done
  git -C "$SB_WORK" add -A; sbcommit -q -m "[Dev] the trunk moves on" >/dev/null 2>&1; n=740
  for k in $kinds; do
    n=$((n + 1)); id="$SB_PREFIX-$n"
    git -C "$SB_WORK" branch -q -f "feature/$id-$k" "refs/keep/$k"
    git -C "$SB_WORK" merge -q --squash "feature/$id-$k" >/dev/null 2>&1; sbcommit -q -m "[QA] $id: squashed" >/dev/null 2>&1
  done
  git -C "$SB_WORK" push -q --force origin "$SB_TRUNK" >/dev/null 2>&1; git -C "$SB_WORK/.kanban-wt" reset -q --hard "origin/$SB_TRUNK"; n=740
  for k in $kinds; do
    n=$((n + 1)); id="$SB_PREFIX-$n"; own="$(git -C "$SB_WORK" log --format=%H --grep="$id: squashed\$" -1 "$SB_TRUNK")"
    [ -n "$own" ] || _fixture_die "${FUNCNAME[0]}: $k was not squashed onto the trunk"
    printf '%s\n' "$own" > "$SB_TMP/gd/rebase-merge/orig-head"
    ( cd "$SB_WORK"; . scripts/lib/kanban-worktree.sh >/dev/null 2>&1; set +e; KWT="$SB_WORK" KWT_UNPUSHED="$(git rev-parse "feature/$id-$k")"; kwt__rebase_is_ours "$SB_TMP/gd" ) || cf "(c, $k) a board op does not know its own rebased commit"
    out="$(_gs_land "$id")"; rc=$?
    { [ "$rc" -eq 1 ] && _has_text "$out" "has already landed on $SB_TRUNK (as ${own:0:9})"; } || cf "(b, $k) a branch that has landed is not known as landed (rc=$rc): $(_gs_brief "$out" 4)"
  done
  [ -z "$(find "${TMPDIR:-/tmp}" -maxdepth 1 -name 'kit-same-change.*' -newer "$SB_TMP/f" 2>/dev/null)" ] || cf "(b) a scratch directory was left behind"
  finish "a change to a UTF-16, binary, NUL-holding or -diff file, one that differs only in blanks, and the same line at another place are not read as another branch's landing, or as a board op's own commit; the branch is kept; a branch that has landed on a trunk that moved is still known"
  teardown
}

# =============================================================================
# =============================================================================
# CASE — A PERSON'S SETTINGS FOR merge, push, THE HUNK AND SUBMODULES CHANGE NOTHING A LANDING OR A CUT DOES.
#   (a) under those that widen a hunk or spoil its blank lines, a branch that still carries its squash-landed base is refused, the trunk
#   having changed a line near by; (b) on a trunk that moved, a card lands with its board property check read and its branch deleted, and a
#   move is published, with no tag of the person's own; (c) the release's clean-tree gate refuses a submodule at another commit than the one
#   recorded, and passes one at that commit that holds only what the project's .gitmodules says to ignore; (d) a cut under push.recurseSubmodules=only and push.followTags=true puts the commit and its one tag on the remote; (e) a card
#   whose whole change is a submodule's new commit lands, though a setting hides that submodule; (f) under those two push settings the pushes a
#   cut prints do what they say when typed: the recovery of a refused push publishes no tag where the trunk moved, taking the cut back
#   keeps an uncommitted edit, and the LOCAL ONLY lines and the AHEAD route publish.
# =============================================================================
_gs_printed_pushes() {   # row (f): a cut whose push the remote refuses, then each printed push typed by the person; the remote and the clone are put back
  local out line said was at tag o="git --git-dir $SB_ORIGIN"
  was="$(git -C "$SB_WORK" rev-parse HEAD)"
  mkdir -p "$SB_ORIGIN/hooks"; printf '#!/bin/sh\nexit 1\n' > "$SB_ORIGIN/hooks/pre-receive"; chmod +x "$SB_ORIGIN/hooks/pre-receive"
  out="$( cd "$SB_WORK" && env RELEASE_TEST_ALLOW_STUB=1 RELEASE_VERIFY_CMD=true RELEASE_BOARD_CMD="$SB_TMP/board-clean.sh" ./scripts/release.sh 1.1.0 2>&1 )" && cf "(f) a cut whose push was refused exited 0"
  rm -f "$SB_ORIGIN/hooks/pre-receive"; at="$(git -C "$SB_WORK" rev-parse HEAD)"
  # The trunk moved: a commit made in the bare repository itself.
  $o update-ref "refs/heads/$SB_TRUNK" "$($o -c user.name=t -c user.email=t@sandbox.invalid commit-tree -p "$was" -m moved "$was^{tree}")"
  line="$(printf '%s\n' "$out" | sed -n 's/^ *Recover: //p' | sed -n 1p)"
  [ -n "$line" ] || cf "(f) a cut whose push failed prints no Recover: line: $(_gs_brief "$out")"
  ( cd "$SB_WORK" && eval "$line" ) >/dev/null 2>&1 && cf "(f) the recovery went through though the trunk had moved: $line"
  [ -z "$($o tag)" ] || { cf "(f) the printed recovery published the tag of a commit that is on no branch there: $line"; $o tag -d v1.1.0 >/dev/null; }
  _has_text "$out" "If git says the trunk moved" || cf "(f) the recovery does not say what to do where the trunk moved: $(_gs_brief "$out")"
  # Each printed way to take the cut back, typed over an edit that is not the cut's: the edit stands. The note of a cut that a signal ended is read, not driven.
  # A pull of the sandbox's unsigned commit is refused under merge.verifySignatures, the person's own rule, so it is off here.
  tag="$(git -C "$SB_WORK" rev-parse refs/tags/v1.1.0)"
  { printf '%s\n' "$out" | sed -n 's/^ *If git says the trunk moved.*make it again: //p'; printf '%s\n' "$out" | sed -n 's/^ *\(git tag -d .*\)$/\1/p'; } > "$SB_TMP/typed"
  [ "$(grep -c . "$SB_TMP/typed")" = 2 ] || cf "(f) the cut prints not two ways to take it back: $(tr '\n' '|' < "$SB_TMP/typed")"
  while IFS= read -r line; do
    echo mine >> "$SB_WORK/lines.txt"
    said="$( cd "$SB_WORK" && export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=merge.verifySignatures GIT_CONFIG_VALUE_0=false && eval "$line" 2>&1 </dev/null )" || cf "(f) the way to take the cut back failed: $line: $(_gs_brief "$said")"
    [ "$(tail -n 1 "$SB_WORK/lines.txt")" = mine ] || cf "(f) taking the cut back threw away an uncommitted edit: $line"
    { ! git -C "$SB_WORK" merge-base --is-ancestor "$at" HEAD && [ -z "$(git -C "$SB_WORK" tag -l v1.1.0)" ]; } || cf "(f) the cut is still there after: $line"
    git -C "$SB_WORK" reset -q --hard "$at"; git -C "$SB_WORK" update-ref refs/tags/v1.1.0 "$tag"
  done < "$SB_TMP/typed"
  ! grep -E 'echo .*git reset --hard' "$SB_WORK/scripts/release.sh" >/dev/null || cf "(f) release.sh prints a git reset --hard, which takes uncommitted edits with it"
  $o update-ref "refs/heads/$SB_TRUNK" "$was"
  printf '%s\n' "$out" | sed -n 's/^     \(git push .*\)$/\1/p' > "$SB_TMP/typed"
  [ "$(grep -c . "$SB_TMP/typed")" = 2 ] || cf "(f) the LOCAL ONLY block prints not two pushes: $(tr '\n' '|' < "$SB_TMP/typed")"
  while IFS= read -r line; do ( cd "$SB_WORK" && eval "$line" ) >/dev/null 2>&1 </dev/null || cf "(f) a LOCAL ONLY line failed: $line"; done < "$SB_TMP/typed"
  { [ "$($o rev-parse "$SB_TRUNK")" = "$at" ] && [ "$($o tag)" = v1.1.0 ]; } || cf "(f) the LOCAL ONLY lines, typed, published not both: $(tr '\n' '|' < "$SB_TMP/typed")"
  # The AHEAD route: the same commit, taken off the remote again, and no tag.
  $o update-ref "refs/heads/$SB_TRUNK" "$was"; $o tag -d v1.1.0 >/dev/null 2>&1; git -C "$SB_WORK" tag -d v1.1.0 >/dev/null
  out="$( cd "$SB_WORK" && ./scripts/release.sh 1.1.0 --dry-run 2>&1 )"; line="$(printf '%s\n' "$out" | sed -n 's/^ *\(git push .*\)$/\1/p' | sed -n 1p)"
  ( cd "$SB_WORK" && eval "${line:-false}" ) >/dev/null 2>&1; [ "$($o rev-parse "$SB_TRUNK")" = "$at" ] || cf "(f) the AHEAD route, typed, publishes nothing: ${line:-no push is printed} $(_gs_brief "$out" 3)"
  $o update-ref "refs/heads/$SB_TRUNK" "$was"; git -C "$SB_WORK" reset -q --hard "$was"; git -C "$SB_WORK" fetch -q origin
}
case_a_card_lands_and_a_tree_is_judged_clean_whatever_a_persons_merge_push_and_submodule_settings() {
  cf_reset
  local b="$SB_PREFIX-751" m="$SB_PREFIX-752" n=752 way kv out rc id all="merge.verifySignatures=true push.followTags=true push.recurseSubmodules=only"
  make_sandbox
  { echo; seq 1 60; } | sed 's/^9$//' > "$SB_WORK/lines.txt"
  ! has_release || seed_release_files 1.1.0
  seed_issue dev_complete "$b" two chore "Stacked" "feature/$b-two"; seed_issue todo "$m" mv chore "Moved" "feature/$m-mv"
  for id in 753 754 755 756; do seed_issue dev_complete "$SB_PREFIX-$id" p chore "Plain" "feature/$SB_PREFIX-$id-p"; done
  publish_sandbox
  for id in 753 754 755; do before_the_verdict seed_branch "$SB_PREFIX-$id" p "P$id.txt"; done
  git -C "$SB_WORK" switch -q -c feature/base; perl -pi -e 's/^10$/ten/; s/^31$/thirty-one/' "$SB_WORK/lines.txt"; git -C "$SB_WORK" add -A; before_the_verdict sbcommit -q -m "[Dev] the base" >/dev/null 2>&1
  git -C "$SB_WORK" switch -q -c "feature/$b-two"; echo two > "$SB_WORK/two.txt"; git -C "$SB_WORK" add two.txt; before_the_verdict sbcommit -q -m "[Dev] $b: work" >/dev/null 2>&1
  git -C "$SB_WORK" push -q -u origin "feature/$b-two" >/dev/null 2>&1; git -C "$SB_WORK" switch -q "$SB_TRUNK"
  perl -pi -e 's/^20$/twenty\nand more/' "$SB_WORK/lines.txt"; git -C "$SB_WORK" add -A; sbcommit -q -m "[Dev] a line near by" >/dev/null 2>&1
  git -C "$SB_WORK" merge -q --squash feature/base >/dev/null 2>&1; sbcommit -q -m "[QA] the base, squashed" >/dev/null 2>&1
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1; git -C "$SB_WORK" branch -qD feature/base
  printf '#!/bin/sh\necho same\n' > "$SB_TMP/same"; chmod +x "$SB_TMP/same"
  for way in none diff.context=25 diff.suppressBlankEmpty=true GIT_DIFF_OPTS=-u25 GIT_EXTERNAL_DIFF="$SB_TMP/same"; do
    case "$way" in diff.*) git -C "$SB_WORK" config "${way%%=*}" "${way#*=}" ;; esac
    out="$( cd "$SB_WORK"; case "$way" in (GIT_*) export "$way" ;; esac; env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec" ./scripts/finish-pr.sh "$b" --dry-run 2>&1 )"; rc=$?
    { [ "$rc" -eq 1 ] && _has_text "$out" 'already squash-landed'; } || cf "(a, ${way%%/*}) a branch that still carries its squash-landed base is not refused for it (rc=$rc): $(_gs_brief "$out" 3)"
    case "$way" in diff.*) git -C "$SB_WORK" config --unset "${way%%=*}" ;; esac
  done

  git -C "$SB_WORK" tag -a mine-alone -m "a tag nobody published"
  for kv in $all; do git -C "$SB_WORK" config "${kv%%=*}" "${kv#*=}"; done
  out="$(_gs_move "$m" in_progress start)"; rc=$?
  { [ "$rc" -eq 0 ] && origin_has_path "progress/in_progress/$m-mv.md"; } || cf "(b) a move is not published under $all (rc=$rc): $(_gs_brief "$out" 4)"
  for way in merge.ff=only merge.ff=false branch.HEAD.mergeOptions=--no-ff; do
    n=$((n + 1)); id="$SB_PREFIX-$n"; git -C "$SB_WORK" config "${way%%=*}" "${way#*=}"
    out="$(_gs_land "$id")"; rc=$?
    { [ "$rc" -eq 0 ] && origin_has_path "P$n.txt" && origin_has_path "progress/qa_complete/$id-p.md"; } || cf "(b, $way) a card does not land on a trunk that moved (rc=$rc): $(_gs_brief "$out" 4)"
    _has_text "$out" 'BOARD_PROPERTY_CHECK: PASS' || cf "(b, $way) the board property check did not run: $(printf '%s\n' "$out" | grep -m1 BOARD_PROPERTY)"
    ! git --git-dir "$SB_ORIGIN" rev-parse -q --verify "refs/heads/feature/$id-p" >/dev/null || cf "(b, $way) the landed branch is still on the remote"
    git -C "$SB_WORK" config --unset "${way%%=*}"
  done
  [ -z "$(git --git-dir "$SB_ORIGIN" tag)" ] || cf "(b) a tag of the person's own was published: $(git --git-dir "$SB_ORIGIN" tag | tr '\n' ' ')"

  if has_release; then
    git -C "$SB_WORK" fetch -q origin; git -C "$SB_WORK" switch -q "$SB_TRUNK"; git -C "$SB_WORK" reset -q --hard "origin/$SB_TRUNK"
    git init -q "$SB_TMP/subsrc"; git -C "$SB_TMP/subsrc" -c user.name=t -c user.email=t@sandbox.invalid commit -q --allow-empty -m one
    git -C "$SB_WORK" -c protocol.file.allow=always submodule add -q "$SB_TMP/subsrc" sub >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: the submodule was not added"
    git -C "$SB_WORK" config -f .gitmodules submodule.sub.ignore untracked; git -C "$SB_WORK" add .gitmodules; sbcommit -q -m "[Dev] a submodule" >/dev/null 2>&1; git -C "$SB_WORK" push -q --no-follow-tags --recurse-submodules=no origin "$SB_TRUNK" 2>/dev/null
    echo built > "$SB_WORK/sub/out.o"; out="$( cd "$SB_WORK" && ./scripts/release.sh 1.1.0 --dry-run 2>&1 )"; rm -f "$SB_WORK/sub/out.o"
    { _has_text "$out" 'preflight' && ! _has_text "$out" 'working tree is not clean'; } || cf "(c) build output the project's .gitmodules ignores stops a cut: $(_gs_brief "$out")"
    git -C "$SB_WORK/sub" -c user.name=t -c user.email=t@sandbox.invalid commit -q --allow-empty -m two
    for way in none diff.ignoreSubmodules=all submodule.sub.ignore=all; do
      [ "$way" = none ] || git -C "$SB_WORK" config "${way%%=*}" "${way#*=}"
      out="$( cd "$SB_WORK" && ./scripts/release.sh 1.1.0 --dry-run 2>&1 )"
      { _has_text "$out" 'working tree is not clean' && _has_text "$out" ' M sub'; } || cf "(c, $way) a submodule at another commit than the recorded one passes the clean-tree gate: $(_gs_brief "$out")"
      out="$( cd "$SB_WORK"; . scripts/lib/kanban-worktree.sh >/dev/null 2>&1; set +e; git add sub; kwt_patch_id . HEAD "$(git write-tree)"; git reset -q -- sub )"
      [ -n "$out" ] || cf "(c, $way) a change to a submodule has no patch id, so its landing is not known"
      [ "$way" = none ] || git -C "$SB_WORK" config --unset "${way%%=*}"
    done
    git -C "$SB_WORK" submodule update -q >/dev/null 2>&1
    write_board_stub "$SB_TMP/board-clean.sh" clean
    _gs_printed_pushes
    out="$( cd "$SB_WORK" && env RELEASE_TEST_ALLOW_STUB=1 RELEASE_VERIFY_CMD=true RELEASE_BOARD_CMD="$SB_TMP/board-clean.sh" ./scripts/release.sh 1.1.0 2>&1 )"; rc=$?
    [ "$rc" -eq 0 ] || cf "(d) the cut exited $rc: $(_gs_brief "$out")"
    [ "$(git --git-dir "$SB_ORIGIN" tag)" = v1.1.0 ] || cf "(d) the remote's tags are [$(git --git-dir "$SB_ORIGIN" tag | tr '\n' ' ')] and not the cut's one"
    [ "$(git --git-dir "$SB_ORIGIN" rev-parse "$SB_TRUNK")" = "$(git -C "$SB_WORK" rev-parse HEAD)" ] || cf "(d) the cut says it was pushed and its commit is not on the trunk"
    id="$SB_PREFIX-756"; way="$(git -C "$SB_WORK/sub" rev-parse HEAD)"
    git -C "$SB_WORK" switch -q -c "feature/$id-p"; git -C "$SB_WORK/sub" -c user.name=t -c user.email=t@sandbox.invalid commit -q --allow-empty -m three; rc="$(git -C "$SB_WORK/sub" rev-parse HEAD)"
    git -C "$SB_WORK" add sub; before_the_verdict sbcommit -q -m "[Dev] $id: the submodule moves" >/dev/null 2>&1
    git -C "$SB_WORK" push -q --no-follow-tags --recurse-submodules=no origin "feature/$id-p" 2>/dev/null; git -C "$SB_WORK" switch -q "$SB_TRUNK"; git -C "$SB_WORK/sub" checkout -q "$way"
    git -C "$SB_WORK" config submodule.sub.ignore all
    out="$(_gs_land "$id")"
    [ "$(git --git-dir "$SB_ORIGIN" rev-parse "$SB_TRUNK:sub")" = "$rc" ] || cf "(e) a card that moves a submodule a setting hides does not land: $(_gs_brief "$out" 4)"
  fi
  finish "whatever a person sets for merge, push, the diff's hunk and submodules, a stacked branch is refused, a move is published and a card lands on a trunk that moved, no tag of the person's own goes out, a cut refuses a submodule at another commit and publishes its commit and its one tag, and a card that only moves a hidden submodule lands"
  teardown
}

# =============================================================================
# CASE — A PERSON WHO SIGNS, WITH THE SIGNATURE SHOWN IN git log. That one setting and no other: the card lands, the commits git makes for
# the person stay signed, and a commit that cannot be signed still fails.
# =============================================================================
case_a_project_that_shows_signatures_lands_and_stays_signed() {
  cf_reset
  local id="$SB_PREFIX-721" out rc
  local L="with signed commits and log.showSignature=true a card lands, its squash is signed, a commit made through the kit's one git is signed, and one whose key is gone fails with git's own status; stall.sh, a cherry-pick and that git's hooks read as without it"
  make_sandbox
  sign_commits_in "$SB_WORK" || { skp "$L" "this machine cannot sign a commit (ssh-keygen, and git 2.34 or later)"; teardown; return; }
  seed_issue dev_complete "$id" sig chore "Signed" "feature/$id-sig"
  publish_sandbox
  before_the_verdict seed_branch "$id" sig SIG.txt
  git -C "$SB_WORK" config log.showSignature true
  out="$(_gs_land "$id")"; rc=$?
  [ "$rc" -eq 0 ] || cf "(a) the landing exited $rc: $(_gs_brief "$out")"
  origin_has_path SIG.txt || cf "(a) the work is not on the trunk"
  git -C "$SB_WORK" fetch -q origin
  [ -z "$(git -C "$SB_WORK" -c log.showSignature=false log --format='%G? %s' "origin/$SB_TRUNK" | grep -v '^G ')" ] || cf "(b) a commit on the trunk is not signed: $(git -C "$SB_WORK" -c log.showSignature=false log --format='%G? %s' "origin/$SB_TRUNK" | grep -v '^G ' | head -2 | tr '\n' '|')"
  ( cd "$SB_WORK" && . scripts/lib/refuse.sh && MSG_OK=1 git commit -q --allow-empty -m "[PM] through the one git" ) >/dev/null 2>&1; rc=$?
  { [ "$rc" -eq 0 ] && [ "$(git -C "$SB_WORK" -c log.showSignature=false log -1 --format='%G? %s')" = "G [PM] through the one git" ]; } || cf "(c) a commit through the one git is not made, or not signed (rc=$rc)"
  out="$(git -C "$SB_WORK" -c user.signingkey="$SB_TMP/no-such-key" commit -q --allow-empty -m "[PM] unsigned" 2>&1)"; rc=$?
  ( cd "$SB_WORK" && . scripts/lib/refuse.sh && MSG_OK=1 git -c user.signingkey="$SB_TMP/no-such-key" commit -q --allow-empty -m "[PM] unsigned" ) >/dev/null 2>&1; [ "$?" = "$rc" ] && [ "$rc" -ne 0 ] || cf "(d) a commit that cannot be signed does not end as git ends it ($rc)"
  # (e) the watchdog reads a commit's date
  out="$( cd "$SB_WORK" && ./scripts/stall.sh --quiet-minutes 60 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(e) stall.sh exited $rc on a remote pushed to just now: $(_gs_brief "$out")"
  # (f) prepare-commit-msg reads the replayed commit's message: an untagged one is still refused
  git -C "$SB_WORK" switch -q -c side; echo p > "$SB_WORK/p.txt"; git -C "$SB_WORK" add p.txt; sbcommit -q -m "no role tag here" >/dev/null 2>&1
  git -C "$SB_WORK" switch -q "$SB_TRUNK"
  out="$( cd "$SB_WORK" && env -u MSG_OK git cherry-pick side 2>&1 )" && cf "(f) a cherry-pick of a commit with no role tag was committed"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — EVERY SHIPPED PROGRAM THAT READS WHAT git PRINTS LOADS THE ONE git FIRST, OR IS NAMED HERE WITH ITS REASON.
#   The programs, the libraries that load it in turn, and the reads are found in the tree. A read is a git call whose output is captured or
#   piped; for a program that never loads it, sourcing a library that reads counts too. (a) a program that reads first and is not named;
#   (b) a named one that no longer needs its name; (c) `env git`, `xargs git`, `exec git` and `command git` go past the function: each is a
#   commit or an ls-remote, which no setting here changes, or carries the options itself. CONTROL: a planted program that reads first is found.
# =============================================================================
_gs_named() {
  cat <<'EOF'
consumers/update_vendored.sh	another project's file, with no scripts/lib beside it; its tag list asks for no columns
modules/design/move-check.d/50-design-pin.sh	run by its path; asks only whether a commit is there, and takes an archive's bytes
modules/design/scripts/design/check-design-cell.py	Python
modules/design/scripts/design/check-design-links.py	Python
modules/design/scripts/design/pin-drift.py	Python; its one caller of git sets the setting back
scripts/finish-pr.sh	compares its libraries with the trunk's before it runs one; ids, refs and names only
scripts/move-issue.sh	as finish-pr.sh
scripts/subtask.sh	as finish-pr.sh
scripts/githooks/post-commit	a git hook; ids only
scripts/githooks/post-merge	a git hook; ids only
scripts/githooks/prepare-commit-msg	a git hook; its one log call sets the setting back
scripts/hooks/agent-message.sh	an agent hook; a path only
scripts/hooks/agent-record.sh	an agent hook; takes only lines in a form of its own
scripts/stall.sh	loads no library that refuses; its one show call sets the setting back
EOF
}
_gs_first_reads() {  # <root> <file>... — "<file><TAB><line>" for each program that reads what git prints before it loads the one git
  local root="$1" f libs="" loads="refuse" readers="" n was; shift
  for f in "$@"; do case "$f" in */lib/*.sh) libs="$libs $f" ;; esac; done
  # the libraries that load it, themselves or through another; then the ones that read
  while :; do
    was="$loads"
    for f in $libs; do
      n="${f##*/}"; n="${n%.sh}"
      case "|$loads|" in *"|$n|"*) continue ;; esac
      grep -E "^[[:space:]]*(if .*)?(\.|source) .*/($loads)\.sh" "$root/$f" >/dev/null 2>&1 && loads="$loads|$n"
    done
    [ "$loads" != "$was" ] || break
  done
  for f in $libs; do
    n="${f##*/}"; n="${n%.sh}"
    case "|$loads|" in *"|$n|"*) continue ;; esac
    [ -z "$(_gs_scan "$root/$f" "$loads" "")" ] || readers="${readers:+$readers|}$n"
  done
  for f in "$@"; do
    case "$f" in */lib/*) continue ;; esac
    n="$(_gs_scan "$root/$f" "$loads" "$readers")"
    [ -z "$n" ] || printf '%s\t%s\n' "$f" "$n"
  done
}
_gs_scan() {  # <file> <libraries that load the one git, a|b> <libraries that read, a|b> — the line of the first read not after a load
  case "$1" in *.py) grep -nE "\[[\"']git[\"']" "$1" | head -1 | cut -d: -f1; return ;; esac
  L="$2" R="$3" awk '
    BEGIN { src = "(^|[ \t{(;&|])([.]|source)[ \t][^#]*/("; load = src ENVIRON["L"] ")[.]sh"; lib = src ENVIRON["R"] ")[.]sh" }
    { s = $0; sub(/^[ \t]*#.*/, "", s) }
    s ~ load { loaded = 1; exit }
    ENVIRON["R"] != "" && s ~ lib && !via { via = NR }
    s ~ /(^|[^\\])([$]\(|<\()(.*[ \t({;&|"])?git[ \t]/ || s ~ /(^|[ \t({;&|])git[ \t][^|]*[^|][|]([^|]|$)/ { print NR; read = 1; exit }
    END { if (!loaded && !read && via) print via }' "$1"
}
case_every_program_that_reads_git_loads_the_one_git_first() {
  cf_reset
  local root="$REAL_REPO_ROOT" rel list="" found f why n=0 t
  while IFS= read -r rel; do
    case "$rel" in ''|*/test/*|*.md) continue ;; esac
    [ -f "$root/$rel" ] || continue
    case "$rel" in *.sh|*.py) : ;; *) head -1 "$root/$rel" 2>/dev/null | grep -aE '^#!.*sh' >/dev/null || continue ;; esac
    list="$list $rel"; n=$((n + 1))
  done <<EOF_GS
$(_shipped_paths "$root")
EOF_GS
  [ "$n" -gt 0 ] || _fixture_die "${FUNCNAME[0]}: no shipped program was read"
  t="$(_tmp_make d kit-gs)"; mkdir -p "$t/scripts/lib"
  printf '. "$D/lib/refuse.sh"\n' > "$t/scripts/lib/again.sh"; printf 'f() { x="$(git log -1)"; }\n' > "$t/scripts/lib/reader.sh"
  printf 'x="$(git log -1)"\n. "$D/lib/refuse.sh"\n' > "$t/scripts/first.sh"
  printf '. "$D/lib/again.sh"\nx="$(git log -1)"\n' > "$t/scripts/after.sh"
  printf '. "$D/lib/reader.sh"\nf\n' > "$t/scripts/through.sh"
  found="$(_gs_first_reads "$t" scripts/lib/again.sh scripts/lib/reader.sh scripts/first.sh scripts/after.sh scripts/through.sh | cut -f1 | tr '\n' ' ')"
  [ "$found" = "scripts/first.sh scripts/through.sh " ] || _fixture_die "${FUNCNAME[0]}: of the planted programs the scan found [$found]"
  rm -rf "$t"

  found="$(_gs_first_reads "$root" $list)"
  while IFS=$'\t' read -r f why; do
    [ -n "$f" ] || continue
    _gs_named | cut -f1 | grep -xF "$f" >/dev/null || cf "(a) $f reads what git prints at line $why before it loads lib/refuse.sh, whose git sets back the settings that change it: load it first, or name the program here with the reason"
  done <<< "$found"
  while IFS=$'\t' read -r f why; do
    case " $list " in *" $f "*) : ;; *) continue ;; esac   # an optional file this project removed
    [ -n "$why" ] || cf "(b) $f is named with no reason"
    printf '%s\n' "$found" | cut -f1 | grep -xF "$f" >/dev/null || cf "(b) $f is named here and no longer reads git before the load: take its name out"
  done <<< "$(_gs_named)"
  for f in $list; do
    case "$f" in *.py|scripts/lib/refuse.sh) continue ;; esac
    why="$(grep -nE '(^|[ (;&|])(env|xargs|exec|command)( +(-[^ ]+|[A-Z_]+=[^ ]+|"[^"]*"|[$][{][^}]*[}]))* +git ' "$root/$f" | grep -vE '^[0-9]+: *#|command -v' \
      | grep -vE ' git (-C [^ ]+ )?(commit|ls-remote) |--no-color.*--no-ext-diff.*--no-textconv' | head -1)"
    [ -z "$why" ] || cf "(c) $f goes past the one git and is neither a commit, an ls-remote nor a call with its own options: $(printf '%s' "$why" | cut -c1-160)"
  done
  finish "every shipped program that reads what git prints loads lib/refuse.sh, whose git sets back the settings that change it, before its first read, or is named with the reason it does not"
}

# =============================================================================
# CASE — update_vendored.sh TAKES THE NEWEST TAG WHERE git PRINTS LISTS IN COLUMNS (column.ui=always).
# =============================================================================
case_update_vendored_takes_the_newest_tag_under_column_output() {
  cf_reset
  local L="update_vendored.sh builds from the newest release tag although column.ui=always puts several tags on a line" list want
  make_sandbox
  [ -f "$SB_WORK/consumers/update_vendored.sh" ] || { teardown; skp "$L" "consumers/ absent"; return; }
  list="$(sed -n 's/^ *TAG=\$(\(git -C "\$CLONE" tag .*\))$/\1/p' "$SB_WORK/consumers/update_vendored.sh")"
  [ -n "$list" ] || _fixture_die "${FUNCNAME[0]}: the line that lists the clone's tags was not found"
  git init -q "$SB_TMP/up"
  git -C "$SB_TMP/up" -c user.name=t -c user.email=t@sandbox.invalid commit -q --allow-empty -m a
  for want in 1.0.0 1.1.0 1.2.0 1.10.0; do git -C "$SB_TMP/up" tag "v$want"; done
  git -C "$SB_TMP/up" config column.ui always
  want="$(CLONE="$SB_TMP/up" RELEASE_TAG_RE='^v[0-9]+\.[0-9]+\.[0-9]+$' COLUMNS=200 bash -c "$list")"
  [ "$want" = v1.10.0 ] || cf "the newest of four tags was read as [$want]"
  finish "$L"
  teardown
}
