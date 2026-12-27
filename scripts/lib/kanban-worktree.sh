#!/usr/bin/env bash
# KIT-CLASS: KIT — the .kanban-wt/ worktree machinery. See process/EXTRACTION.md.
#
# FOR BOARD FILES ONLY. This is the one checkout on the trunk while the main one is on a work
# branch, so it reads as a spare clean tree, and it is not one: its HEAD and its push target ARE
# the trunk, so anything present here is one commit from the trunk with no branch and no gate.
# Do not build here, materialise files here, `git checkout <ref> -- .` into here or run a
# blanket `git add -A` here. The checkout route stages its payload, so a plain `git commit`
# carries it past every guard below (process/contracts/kanban-worktree.md § 1).
#
# Sourced by every script that touches the board (derive them: grep -l kanban-worktree.sh
# scripts/*.sh). Every kanban git operation (the `git mv`, the Activity append, the commit, the
# push) happens in a STANDING worktree, `.kanban-wt/` at the repo root, gitignored. The operator's
# checkout is NEVER switched: on the trunk with a clean tree it is fast-forwarded after a
# successful op, otherwise left untouched.
#
# DETACHED, because `git worktree add .kanban-wt <trunk>` fails while the trunk is checked out in
# the main worktree. Every op fetches and resets to <remote>/<trunk>, commits, and pushes
# HEAD:<trunk>. The local trunk ref is advanced separately, never by update-ref on a ref checked
# out elsewhere (that desyncs that worktree). kwt__ensure_detached checks the invariant on every
# op rather than assuming it.
#
# Preflight for a launch that spins up parallel legs:
#   git worktree list | grep '\.kanban-wt'
#   # must show:  …/.kanban-wt   <sha>  (detached HEAD)
#
# Public API (all operate on the globals exported by kwt_resolve):
#   kwt_hold_output        → (lib/hold-output.sh) call in a script that commits here, before its first write that follows
#                            a commit or the lock (a refusal-only preamble may come first): its stdout
#                            and stderr then survive a caller that closes its pipe (`op | head -1`)
#   kwt_resolve            → sets MAIN_ROOT, KWT, KWT_LOCK, DEFAULT_BRANCH
#   kwt_lock               → acquire the mkdir-atomic lock (timeout + liveness-aware
#                            serialized reap of an abandoned lock)
#   kwt_unlock             → release the lock (also armed via trap on EXIT; a script that
#                            locks ends with `exit 0` — lib/exit-trap.sh says why)
#   kwt_bootstrap          → ensure $KWT is a registered detached worktree
#   kwt_sync               → fetch the remote + reset --hard the worktree to the tip;
#                            ABORTS first if the worktree holds uncommitted tracked
#                            changes (unless KWT_DISCARD_DIRTY=true) or any commit
#                            not yet on <remote>/<trunk> (no opt-out — see below).
#                            Reports what it did in KWT_SYNCED.
#   kwt_finalize           → push HEAD:<trunk>, then conditionally advance the
#                            operator's checkout / local branch ref
#   kwt_open_subtasks <id> → print each card of <id>'s subtask tree neither in qa_complete/ nor declined/
#
# The sourcing script owns shell options. A refusal on STATE goes through kit_refuse and ends the op;
# a function returns nonzero only where its caller must keep control (kwt_finalize, whose callers
# report what was and was not published), and the return is marked by lib/refuse.sh's rule.
#
# CALLER CONTRACT: the push-helper load below refuses with a non-zero return, which stops only a
# caller that runs `set -e` or checks the status of its `. lib/kanban-worktree.sh`. Do one. The
# shape to copy (-F, so no grep reads the `$` as an anchor):
#   grep -rnF '! . "$CONFIG"' scripts

# ---------------------------------------------------------------------------
# THE PUBLICATION REMOTE for every kit operation, board and release alike: the one authoritative
# definition contracts/config-seam.md requires. Default `origin`; for a fork or mirror:
#   KWT_REMOTE=upstream ./scripts/move-issue.sh …
# A remote NAME, never a URL: the trunk resolves through refs/remotes/$KWT_REMOTE/HEAD, and a URL
# falls silently through to KWT_TRUNK_LAST_RESORT. The prefix is narrower than the meaning, and
# renaming it would silently ignore every current setter.
# ---------------------------------------------------------------------------
KWT_REMOTE="${KWT_REMOTE:-origin}"

# ---------------------------------------------------------------------------
# The trunk chain's LAST link, a named constant: kit-init.sh and the self-test derive the
# shipped value from this line, so keep its shape.
KWT_TRUNK_LAST_RESORT="${KWT_TRUNK_LAST_RESORT:-main}"

# ---------------------------------------------------------------------------
# The push-race wrapper (push-retry.sh): sourced, never re-implemented.
#
# `${BASH_SOURCE[0]:-$0}`, never a bare `${BASH_SOURCE[0]}`: outside bash that is unset,
# `dirname ""` is `.`, and the source silently resolves against $PWD.
#
# A FAILED LOAD REFUSES: otherwise kwt_finalize's push branch fires on a missing function and
# misreports it as a push failure (contracts/config-seam.md § 2: a degraded path refuses and
# names the seam).
# ---------------------------------------------------------------------------
KWT_LIB_DIR="$(CDPATH= cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
# shellcheck source=push-retry.sh
if [ ! -f "$KWT_LIB_DIR/push-retry.sh" ] || ! . "$KWT_LIB_DIR/push-retry.sh"; then
  {
    echo "Error: scripts/lib/kanban-worktree.sh could not load its push helper."
    echo "       Looked for: $KWT_LIB_DIR/push-retry.sh"
    echo "       That file is the ONE definition of the push-race retry"
    echo "       (git_push_with_retry) every trunk-publishing op goes through."
    echo "       Without it a board move pushes ONCE with no retry, and a lost"
    echo "       race leaves the commit local and unpublished."
    echo "       This library REFUSES to load half-defined rather than let the"
    echo "       next kwt_finalize report a missing function as a push failure."
    echo "       Restore it:  git checkout \$(git log -1 --format=%h --diff-filter=AM -- scripts/lib/push-retry.sh) -- scripts/lib/push-retry.sh"
    echo "       If git status then shows it staged, its deletion was committed: commit it on the trunk and push it, then re-run."
  } >&2
  return 1 2>/dev/null || exit 1   # exit-class: internal
fi
# The EXIT-trap helper kwt_lock arms: a script that locks must END with `exit 0` (exit-trap.sh).
# shellcheck source=exit-trap.sh
if [ ! -f "$KWT_LIB_DIR/exit-trap.sh" ] || ! . "$KWT_LIB_DIR/exit-trap.sh"; then
  echo "Error: scripts/lib/kanban-worktree.sh could not load $KWT_LIB_DIR/exit-trap.sh." >&2
  echo "       Restore it:  git checkout \$(git log -1 --format=%h --diff-filter=AM -- scripts/lib/exit-trap.sh) -- scripts/lib/exit-trap.sh" >&2
  echo "       If git status then shows it staged, its deletion was committed: commit it on the trunk and push it, then re-run." >&2
  return 1 2>/dev/null || exit 1   # exit-class: internal
fi
# The state refusals below go through kit_refuse (refuse.sh), so each leaves a record and a route.
# shellcheck source=refuse.sh
if [ ! -f "$KWT_LIB_DIR/refuse.sh" ] || ! . "$KWT_LIB_DIR/refuse.sh"; then
  echo "Error: scripts/lib/kanban-worktree.sh could not load $KWT_LIB_DIR/refuse.sh." >&2
  echo "       Restore it:  git checkout \$(git log -1 --format=%h --diff-filter=AM -- scripts/lib/refuse.sh) -- scripts/lib/refuse.sh" >&2
  echo "       If git status then shows it staged, its deletion was committed: commit it on the trunk and push it, then re-run." >&2
  return 1 2>/dev/null || exit 1   # exit-class: internal
fi
# kwt_hold_output, which a script that commits here calls so `<op> | head -1` cannot stop it between
# its commit and its push (hold-output.sh says how).
# shellcheck source=hold-output.sh
if [ ! -f "$KWT_LIB_DIR/hold-output.sh" ] || ! . "$KWT_LIB_DIR/hold-output.sh" \
   || ! command -v kwt_hold_output >/dev/null 2>&1; then
  echo "Error: scripts/lib/kanban-worktree.sh could not load kwt_hold_output from $KWT_LIB_DIR/hold-output.sh." >&2
  echo "       Without it a closed output pipe stops a board op between its commit and its push." >&2
  echo "       Restore it:  git checkout \$(git log -1 --format=%h --diff-filter=AM -- scripts/lib/hold-output.sh) -- scripts/lib/hold-output.sh" >&2
  echo "       If git status then shows it staged, its deletion was committed: commit it on the trunk and push it, then re-run." >&2
  return 1 2>/dev/null || exit 1   # exit-class: internal
fi
# ...and REACHABLE: a file that sources without defining these is the same outage.
if ! command -v git_push_with_retry >/dev/null 2>&1 \
   || ! command -v git_report_ahead_behind >/dev/null 2>&1 \
   || ! command -v git_refuse_unpublished_trunk >/dev/null 2>&1; then
  {
    echo "Error: $KWT_LIB_DIR/push-retry.sh sourced, but git_push_with_retry,"
    echo "       git_report_ahead_behind and/or git_refuse_unpublished_trunk is NOT DEFINED. The file is"
    echo "       present and loadable; it no longer provides what this library"
    echo "       calls, so kwt_finalize would publish without a retry."
  } >&2
  return 1 2>/dev/null || exit 1   # exit-class: internal
fi

# ---------------------------------------------------------------------------
# Root + trunk resolution, from the main worktree, a feature worktree or .kanban-wt: the common
# git dir's dirname is the main repo root.
#
# The common dir is made absolute by `cd … && pwd -P`, not `--path-format=absolute`, which git
# before 2.31 echoes back as the answer and exits 0. The query runs from the top level
# (`--show-cdup`) because git before 2.13 answers relative to it. Every `cd` clears CDPATH, which
# would otherwise redirect a relative `cd` and print into the captured answer.
#
# NOT `git worktree list --porcelain` (progress-record.sh's route): its fallback is this checkout,
# and the lock and the standing worktree must be ONE per repository, whichever checkout asks.
#
# THE TRUNK: <remote>/HEAD → init.defaultBranch → KWT_TRUNK_LAST_RESORT, and every step below the
# first WARNS. Not a refusal: read-only callers (check-board.sh in the SessionStart hook) must
# still run. kit-init.sh's `--trunk` cross-checks <remote>/HEAD, so an initialized repository
# stays on step 1.
# ---------------------------------------------------------------------------
kwt_resolve() {
  local cdup named common_dir settle
  cdup="$(git rev-parse --show-cdup 2>/dev/null)" &&
    named="$(CDPATH= cd "./$cdup" && git rev-parse --git-common-dir 2>/dev/null)" &&
    [ -n "$named" ] || kit_refuse 1 not-in-git-repository \
    "Error: not inside a git repository." \
    "Next: run it from the project's repository (the directory holding scripts/ and progress/; the directory a session starts in is the operator's to set: file it through ./scripts/ask.sh and carry on), then re-run."
  common_dir="$(CDPATH= cd "./$cdup" 2>/dev/null && CDPATH= cd "$named" 2>/dev/null && pwd -P)" || {
    echo "Error: git names '$named' as this repository's common git directory, and it" >&2
    echo "       could not be entered from '$PWD/$cdup'." >&2
    return 1   # return-class: internal
  }
  MAIN_ROOT="$(dirname "$common_dir")"
  KWT="$MAIN_ROOT/.kanban-wt"
  KWT_LOCK="$MAIN_ROOT/.kanban-wt.lock"

  DEFAULT_BRANCH="$(git -C "$MAIN_ROOT" symbolic-ref --short "refs/remotes/$KWT_REMOTE/HEAD" 2>/dev/null | sed "s|^$KWT_REMOTE/||" || true)"
  if [ -z "$DEFAULT_BRANCH" ]; then
    settle="$(kit_trunk_fetch "$MAIN_ROOT" "$KWT_REMOTE" "<your-trunk>") && git remote set-head $KWT_REMOTE <your-trunk>"   # set-head needs the branch fetched
    DEFAULT_BRANCH="$(git -C "$MAIN_ROOT" config --get init.defaultBranch 2>/dev/null || true)"
    if [ -n "$DEFAULT_BRANCH" ]; then
      {
        echo "Warning: the trunk was NOT confirmed — $KWT_REMOTE/HEAD is not set, so this op fell"
        echo "         back to STEP 2 of the chain (git config init.defaultBranch) and is treating"
        echo "         '$DEFAULT_BRANCH' as the trunk. If that is wrong, a board move is refused, or is pushed to"
        echo "         that branch where $KWT_REMOTE has one. Settle it once (the operator's act: file it through ./scripts/ask.sh and carry on):"
        echo "           $settle"
      } >&2
    else
      DEFAULT_BRANCH="$KWT_TRUNK_LAST_RESORT"
      {
        echo "Warning: the trunk is a GUESS — neither $KWT_REMOTE/HEAD nor git config"
        echo "         init.defaultBranch is set, so this op fell through to STEP 3 of the chain,"
        echo "         the kit's last-resort literal '$DEFAULT_BRANCH' (KWT_TRUNK_LAST_RESORT in"
        echo "         scripts/lib/kanban-worktree.sh). If that is wrong, a board move is refused, or is pushed to"
        echo "         that branch where $KWT_REMOTE has one. Settle it once (the operator's act: file it through ./scripts/ask.sh and carry on):"
        echo "           $settle"
        echo "         (or run ./scripts/kit-init.sh --prefix <P> --trunk <your-trunk> on a fresh repo; the operator's act: file it through ./scripts/ask.sh and carry on)"
      } >&2
    fi
  fi

  export MAIN_ROOT KWT KWT_LOCK DEFAULT_BRANCH
  return 0
}

# ---------------------------------------------------------------------------
# mkdir-atomic lock: exactly one contender wins the create; poll up to KWT_LOCK_WAIT. A held
# lock is reaped only when its holder is provably gone (same host and PID dead → at once;
# cross-host or unknown → by age). The reap is serialised behind a one-winner `mkdir .reap`
# claim and re-confirmed under it, and a fresh lock cannot exist while the dead one occupies the
# path, so a live holder's lock is never removed, however slow its op. On timeout: a message, a
# non-zero return, and nothing touched.
# ---------------------------------------------------------------------------
KWT_LOCK_HELD=false
KWT_LOCK_WAIT="${KWT_LOCK_WAIT:-30}"      # seconds to wait for a held lock
KWT_LOCK_STALE="${KWT_LOCK_STALE:-120}"   # seconds after which a held lock is considered stale
                      # (cross-host / unknown-holder fallback; same-host uses PID liveness)
KWT_REAP_STALE=10     # seconds after which a `.reap` claim dir is considered orphaned
                      # (a reap completes in ms — a survivor means the reaper crashed;
                      #  cleared by the next contender so a leak can't wedge us).

# Portable file-mtime (epoch seconds). GNU stat (`-c %Y`, Linux) OR BSD stat (`-f %m`,
# macOS); 0 if neither works (treated as "very old" → cleanable). GNU first: its `stat -f`
# is a different option (filesystem status) that prints a block to stdout and exits 1.
kwt__mtime() {
  stat -c %Y "$1" 2>/dev/null || stat -f %m "$1" 2>/dev/null || echo 0
}

# Set true by a consumer's --discard-dirty: kwt_sync then resets over uncommitted tracked
# changes instead of aborting.
KWT_DISCARD_DIRTY=false
# Set true, after sourcing this file, by a consumer that takes --discard-dirty: kwt_sync's dirty refusal then names the flag
# for the command that was run, and otherwise names the commands that take it. A declaration, not a knob.
KWT_TAKES_DISCARD=false
# Set true by kwt_sync once the board worktree is as the sync left it (clean, or reset by --discard-dirty), and cleared by
# kwt_unlock. While it is true and the lock is held, anything uncommitted in the board worktree was written by this op, and
# kwt_unlock puts it back. A sync that refused over what it found never sets it. A report for kwt_unlock, not a knob.
KWT_CLEAN_AT_SYNC=false

# Set by kwt_sync: true when it fetched and reset to the tip, false when it proceeded offline
# on LOCAL state. A report, not a knob; declared so a `set -u` caller may read it.
KWT_SYNCED=false

# Set by kwt_commit to the commit it made; cleared by kwt_finalize once that commit is pushed (or reported).
# Still set when kwt_unlock runs means the op ended between the two. A report, not a knob.
KWT_UNPUSHED=""
# Set by finish-pr.sh around the squash's kwt_commit to "<issue><TAB><branch><TAB><the sha the landing read>": the commit's record line then
# marks it a landing, which a later sync publishes only as a fast-forward and otherwise drops (kwt__publish_recorded). Empty for every other
# commit. KWT_UNPUSHED_LANDING is true while the commit KWT_UNPUSHED names is such a landing, so what an ended op prints names that route.
KWT_RECORD_LANDING=""
KWT_UNPUSHED_LANDING=false
# Set true by a consumer that changes nothing (finish-pr.sh --dry-run): kwt_sync then publishes and resets nothing over commits an earlier op
# recorded, and says what a real sync would do with them (KWT_WOULD_PUBLISH, KWT_WOULD_LANDINGS). Initialised here, so an exported value never
# reaches a caller that did not set it.
KWT_NO_PUBLISH=false
KWT_WOULD_PUBLISH=""
KWT_WOULD_LANDINGS=""
# Set by kwt__publish_recorded when a landing it would drop is no longer held by its branch: "<squash><TAB><issue><TAB><branch><TAB><read sha>".
# kwt_sync then refuses kanban-sync-landing-stale. A report, not a knob.
KWT_STALE_LANDING=""
# Set by kwt_commit to the board worktree's HEAD BEFORE `git commit` runs and cleared once it returns. Still set when
# kwt_unlock runs means the op ended INSIDE the commit (a signal): if HEAD moved, the commit exists and is unpushed
# although KWT_UNPUSHED, which is set after the command returns, never was. A report, not a knob.
KWT_COMMITTING_FROM=""
# True once kwt_sync has found no rebase in progress in the kanban worktree: a rebase seen at the exit that is rebasing
# this op's own commit (kwt__rebase_is_ours) is then the retry's, and only that one is aborted. A report for kwt_unlock, not a knob.
KWT_REBASE_OURS=false

# The commands that publish a commit left in $KWT; kwt_finalize's push failure and kwt_unlock each print them
# under their own `Next:` line.
kwt__publish_next() {
  # kit-route: git -C '$KWT' => the operator's act, named so in this statement
  echo "       Each of the two commands is the operator's act:
         git -C '$KWT' fetch $KWT_REMOTE $DEFAULT_BRANCH && git -C '$KWT' rebase $KWT_REMOTE/$DEFAULT_BRANCH
         git -C '$KWT' push $KWT_REMOTE HEAD:$DEFAULT_BRANCH"
}

# What happens to a LANDING's squash left unpublished in $KWT (KWT_UNPUSHED_LANDING), for kwt_finalize's push failure and kwt_unlock: the next
# sync publishes it only as the fast-forward the gate read, and otherwise drops it and names the re-run. Nothing to do by hand, and the
# publish route printed is the push alone, never the rebase kwt__publish_next offers an ordinary commit: a rebased squash is a tree no gate read.
# kwt__landing_left_next [<kwt__landings_past lines>] — with lines, the landing is under this op's own commit (its offline sync built on it).
kwt__landing_left_next() {
  if [ -n "${1:-}" ]; then
    echo "       Under it is a landing's squash an earlier op could not publish ($(printf '%s\n' "$1" | cut -f2 | tr '\n' ' ' | sed 's/ $//')), which is published only as the tree its gate read, so nothing was rebased: once $KWT_REMOTE answers, the next board op's sync publishes them all if $KWT_REMOTE/$DEFAULT_BRANCH has not moved, and if the trunk has moved it drops the squash and its record, keeps every other commit, this one included, and names the re-run of the landing, ./scripts/finish-pr.sh <id>."
  else
    echo "       It is a landing's squash, recorded as one: once $KWT_REMOTE answers, the next board op's sync publishes it if $KWT_REMOTE/$DEFAULT_BRANCH has not moved (a fast-forward, the tree its gate read), and if the trunk has moved it drops the squash and its record and names the re-run of the landing, ./scripts/finish-pr.sh <id>, which gates it on the trunk as it is then."
  fi
  # kit-route: git -C '$KWT' => the operator's act, named so in this Next:
  echo "Next: nothing by hand; the next board op does the above. To publish it yourself instead, only while $KWT_REMOTE/$DEFAULT_BRANCH has not moved (the operator's act: file it through ./scripts/ask.sh and carry on; a refused push means the trunk moved, so leave it to the next board op):
         git -C '$KWT' push $KWT_REMOTE HEAD:$DEFAULT_BRANCH"
}

# The other way out of a commit left in $KWT, for kwt_finalize's push failure and kwt_sync's unpushed refusal: when the
# commit is one op's own and that op's command is still known, the operator discards it and the reader runs the command again. Printed as an
# option under the publish route, never as the route: a commit that is not one op's own is not this tool's to discard.
kwt__discard_next() {
  # kit-route: git -C '$KWT' => the operator's act, named so in this statement
  echo "      Or, if EVERY commit left there is one op's own and you still have that op's command, the operator's act is to discard them,
      and yours then to run that command again; the board is then as the trunk has it, and nothing else is lost:
         git -C '$KWT' reset --hard $KWT_REMOTE/$DEFAULT_BRANCH"
}

# kwt__replay_line <sha> — print the move-issue.sh command that makes the board move commit <sha> made, or return 1. A commit is a board
# move when what it changed is one card renamed between progress/ columns (or one card edited in place, for a note) plus the single Activity
# line the mover appends, and its subject says the same. That is read from the commit's content, so a subject typed by hand proves nothing,
# and a commit made by hand in this exact shape does what the printed command does, through the mover's checks.
kwt__replay_line() {
  local sha="$1" ns status src dest dcol scol base id role after tgt note enote subj added rest line q
  ns="$(git -C "$KWT" -c core.quotePath=off diff-tree -r -M --no-commit-id --name-status "$sha" 2>/dev/null)"
  # One path changed: one line of the listing. That one line is added and none removed is read from the patch, below.
  case "$ns" in ''|*$'\n'*) return 1 ;; esac   # return-class: predicate
  IFS=$'\t' read -r status src dest <<< "$ns"
  case "$status" in
    R*) : ;;
    M) dest="$src" ;;
    *) return 1 ;;   # return-class: predicate
  esac
  case "$dest" in progress/*/*.md) : ;; *) return 1 ;; esac   # return-class: predicate
  base="${dest##*/}"; dcol="${dest#progress/}"; dcol="${dcol%%/*}"
  [ "progress/$dcol/$base" = "$dest" ] || return 1   # return-class: predicate
  # The column is printed into a command, so it must be a plain name.
  case "$dcol" in ''|*[!A-Za-z0-9_-]*) return 1 ;; esac   # return-class: predicate
  case "$status" in
    R*) scol="${src#progress/}"; scol="${scol%%/*}"; [ "$src" = "progress/$scol/$base" ] || return 1 ;;  # return-class: predicate
  esac
  subj="$(git -C "$KWT" log -1 --format=%s "$sha" 2>/dev/null)"
  added="$(git -C "$KWT" diff-tree -p -U0 -M --no-commit-id --text "$sha" 2>/dev/null | LC_ALL=C awk '/^@@ /{b = 1; next} b && /^\+/{n++; print substr($0, 2)} b && /^-/{n = 2} END{if (n != 1) print "\nmore"}')"
  case "$added" in *$'\n'*) return 1 ;; "- "*) : ;; *) return 1 ;; esac   # return-class: predicate
  line="${added#- }"; rest="${line#* }"
  case "$rest" in "["*"] "*) : ;; *) return 1 ;; esac   # return-class: predicate
  role="${rest#\[}"; role="${role%%\] *}"; after="${rest#*\] }"
  case "$role" in ''|*[!A-Za-z0-9_-]*) return 1 ;; esac   # return-class: predicate
  case "$subj" in "[$role] "*) subj="${subj#"[$role] "}" ;; *) return 1 ;; esac  # return-class: predicate
  id="${subj%% *}"
  case "$id" in ''|*[!A-Za-z0-9._-]*) return 1 ;; esac   # return-class: predicate
  case "$base" in "$id-"*) : ;; *) return 1 ;; esac   # return-class: predicate
  case "$status" in
    R*)
      case "$after" in "→ "*": "*) : ;; *) return 1 ;; esac   # return-class: predicate
      tgt="${after#→ }"; tgt="${tgt%%: *}"; enote="${after#"→ $tgt: "}"
      [ "$tgt" = "$dcol" ] || return 1   # return-class: predicate
      case "$subj" in "$id → $tgt: "*) note="${subj#"$id → $tgt: "}" ;; *) return 1 ;; esac ;;  # return-class: predicate
    *)
      case "$after" in "NOTE: "*) enote="${after#NOTE: }" ;; *) return 1 ;; esac  # return-class: predicate
      case "$subj" in "$id NOTE: "*) note="${subj#"$id NOTE: "}" ;; *) return 1 ;; esac ;;  # return-class: predicate
  esac
  [ -n "$note" ] || return 1   # return-class: predicate
  [ "$enote" = "$note" ] || case "$enote" in "$note (verdict read at "*")") : ;; *) return 1 ;; esac   # return-class: predicate
  q="$(printf '%s' "$note" | sed "s/'/'\\\\''/g")"
  case "$status" in
    R*) printf './scripts/move-issue.sh %s %s --role %s --note %s\n' "$id" "$tgt" "$role" "'$q'" ;;
    *)  printf './scripts/move-issue.sh %s --note-only --role %s --note %s\n' "$id" "$role" "'$q'" ;;
  esac
}

# kwt__replay_lines — kwt__replay_line for every commit the board worktree holds past <remote>/<trunk>, oldest first; nothing, and 1, unless every one is a board move.
kwt__replay_lines() {
  local shas sha one all=""
  shas="$(git -C "$KWT" log --reverse --format=%H "$KWT_REMOTE/$DEFAULT_BRANCH..HEAD" 2>/dev/null)" || return 1   # return-class: predicate
  [ -n "$shas" ] || return 1   # return-class: predicate
  while IFS= read -r sha; do
    [ -n "$sha" ] || continue
    one="$(kwt__replay_line "$sha")" || return 1   # return-class: predicate
    all="${all}${one}"$'\n'
  done <<< "$shas"
  printf '%s' "$all"
}

# Set by kwt_finalize to the commit that ACTUALLY LANDED, read after the push. Callers print
# this, never a sha captured earlier: a retried push rebases, which makes a new commit. A
# report, not a knob.
KWT_LANDED_SHA=""

# Echoes "yes" if the CURRENT lock holder is provably abandoned:
#   - same host + holder PID no longer exists, or exists but began after the lock was taken (the pid
#     was reused: a live process cannot hold a lock older than itself); or
#   - cross-host / unknown PID + lock older than KWT_LOCK_STALE, by the epoch info records, or by the lock
#     directory's time when info gives no number (absent, unreadable, corrupt).
# Liveness is `kill -0` OR `ps -p`, so another user's live process (EPERM) is not taken for
# dead; a holder `ps -o stat=` names with a Z has exited and only waits for its parent to reap
# it, and both probes still answer for it, so it is dead. When ps cannot say, the probes stand.
# The `|| true` on the seds is load-bearing: a loser may poll between the winner's mkdir
# and its `info` write.
kwt__lock_abandoned() {
  local p h e a my et ets
  p="$(sed -n 's/^pid=//p'   "$KWT_LOCK/info" 2>/dev/null | head -1 || true)"
  h="$(sed -n 's/^host=//p'  "$KWT_LOCK/info" 2>/dev/null | head -1 || true)"
  e="$(sed -n 's/^epoch=//p' "$KWT_LOCK/info" 2>/dev/null | head -1 || true)"
  my="$(hostname 2>/dev/null || echo '?')"
  if [ -n "$p" ] && [ -n "$h" ] && [ "$h" = "$my" ]; then
    # Alive if the process EXISTS by either probe and is not a zombie; only "gone" is abandoned.
    if kill -0 "$p" 2>/dev/null || ps -p "$p" >/dev/null 2>&1; then
      case "$(ps -o stat= -p "$p" 2>/dev/null | tr -d ' \t')" in
        Z*) ;;                                # exited, not yet reaped → dead holder
        *)
          # etime is [[dd-]hh:]mm:ss; 5s of slack covers its rounding to the second.
          et="$(ps -o etime= -p "$p" 2>/dev/null | tr -d ' \t')"
          if [ -n "$et" ] && [ -n "$e" ] && [ -z "${e//[0-9]/}" ]; then
            ets="$(printf '%s' "$et" | awk -F'[-:]' '{ n=NF; if (n==2) s=$1*60+$2; else if (n==3) s=$1*3600+$2*60+$3; else if (n==4) s=$1*86400+$2*3600+$3*60+$4; else s=-1; print s }')"
            if [ "${ets:--1}" -ge 0 ] 2>/dev/null && [ $(( $(date +%s) - ets )) -gt $(( e + 5 )) ]; then
              echo yes                        # began after the lock: the pid was reused
            fi
          fi
          return 0 ;;                         # exists (any user) → not abandoned unless reused, above
      esac
    fi
    echo yes                                  # gone → dead holder
    return 0
  fi
  # cross-host / unknown PID → age fallback. Guard the arithmetic against a
  # non-numeric (corrupt/partially-written) epoch so it can't mis-evaluate.
  if [ -n "$e" ] && [ -z "${e//[0-9]/}" ]; then
    a=$(( $(date +%s) - e ))
    [ "$a" -gt "$KWT_LOCK_STALE" ] && echo yes
    return 0
  fi
  # NO USABLE EPOCH (no info, an unreadable one, or an epoch that is not a number): the lock directory's own time is the age. A holder
  # claims the lock only after it reads its token back from info (kwt_lock's verify-after-acquire), so such a lock has no living owner
  # but one in the milliseconds between its mkdir and its stamp, far below KWT_LOCK_STALE; one that stalls there longer is reaped before it
  # has acted, and since no stamp clobbers another, it holds the lock again only if it stamps first (kwt_lock). Without this, a holder killed between the two
  # left a lock nothing reaped, while the refusal said age would. A time the stat cannot read (0) decides nothing.
  local m
  m="$(kwt__mtime "$KWT_LOCK")"
  if [ -n "$m" ] && [ -z "${m//[0-9]/}" ] && [ "$m" -gt 0 ]; then
    a=$(( $(date +%s) - m ))
    [ "$a" -gt "$KWT_LOCK_STALE" ] && echo yes
  fi
  return 0
}

# kwt__lock_live_holder — echoes "yes" when the lock's info records a holder (a pid or a host) that kwt__lock_abandoned does not read
# as gone. A failed reap stands until this says yes. "Not abandoned" is not the test: a removal that failed part-way can take info
# and leave the directory young, so the lock reads unrecorded and too new to reap, and it is still the lock the reap failed on;
# a lock a live op made again records that op. Limit: in the moment between that op's mkdir and its stamp it records nobody.
kwt__lock_live_holder() {
  local p h
  p="$(sed -n 's/^pid=//p'  "$KWT_LOCK/info" 2>/dev/null | head -1 || true)"
  h="$(sed -n 's/^host=//p' "$KWT_LOCK/info" 2>/dev/null | head -1 || true)"
  [ -n "$p$h" ] || return 0
  [ "$(kwt__lock_abandoned)" = "yes" ] || echo yes
  return 0
}

kwt_lock() {
  local waited=0 myhost tok back reap_err="" reap_failed=false reap_warned=false reap_mt=""
  myhost="$(hostname 2>/dev/null || echo '?')"
  while true; do
    if mkdir "$KWT_LOCK" 2>/dev/null; then
      # Won the create. Stamp who/when + a UNIQUE token for verify-after-acquire.
      # THE STAMP NEVER CLOBBERS (noclobber is an exclusive create): a holder that stalled between its mkdir and here for longer
      # than KWT_LOCK_STALE has been reaped by age, and the lock it finds may be another op's, already stamped. Overwriting that
      # stamp let both ops go on. An info already there means the claim is lost; the read-back below then fails and it waits again.
      # (If this stamp lands first in a lock the other op just made, the other op's stamp is the one refused: one holder either way.)
      tok="$$.$(date +%s).${RANDOM:-0}"
      ( set -C; printf 'pid=%s\nepoch=%s\nhost=%s\ntoken=%s\n' "$$" "$(date +%s)" "$myhost" "$tok" > "$KWT_LOCK/info" ) 2>/dev/null || true
      # Verify-after-acquire: if a racing stealer wiped + recreated our fresh lock
      # in the gap, the token won't match — do NOT claim ownership (which would
      # double-hold and let our EXIT trap delete the thief's lock); loop instead.
      back="$(sed -n 's/^token=//p' "$KWT_LOCK/info" 2>/dev/null | head -1 || true)"
      if [ "$back" = "$tok" ]; then
        KWT_LOCK_HELD=true
        kit_on_exit 'kwt_unlock'
        # A signal to the op ends it only once the git command it is running (a push) has returned: bash
        # runs a trap after its foreground command, so the lock is never released over a push still in flight.
        # A hung git command (a push or fetch to a remote that stops answering) needs KILL, which still leaves a push orphaned.
        trap 'exit 143' TERM
        trap 'exit 129' HUP
        trap 'exit 130' INT
        return 0
      fi
      continue
    fi

    # Held. Steal only if provably abandoned, behind the one-winner reap claim (see the lock
    # block above); after the removal everyone re-contends on the mkdir.
    if [ "$(kwt__lock_abandoned)" = "yes" ]; then
      if mkdir "${KWT_LOCK}.reap" 2>/dev/null; then
        # Won the reap claim → re-confirm under the claim and remove the dead lock,
        # then retry the acquire immediately.
        # A REMOVAL THAT FAILS (a permission, a read-only filesystem) is not retried at once: under `set -e` the bare `rm` ended the op
        # with rm's own words and no refusal, and without it the loop came straight back here and never counted a second of the wait.
        # It now falls through to the bounded wait, warns once, and the refusal names the removal as the operator's act.
        reap_failed=false
        if [ "$(kwt__lock_abandoned)" = "yes" ]; then
          [ -n "$reap_err" ] || echo "Warning: kanban lock at $KWT_LOCK looked abandoned — reaping it. If its op was killed during its push, that push may still be in flight, and this op may then refuse (kanban-sync-unpushed) a commit that lands seconds later: re-run once first." >&2
          # The lock's time before the first removal: one that fails part-way removes an entry, which resets the directory's time, so the refusal's age is read from this.
          [ -n "$reap_err" ] || reap_mt="$(kwt__mtime "$KWT_LOCK")"
          if ! reap_err="$(rm -rf "$KWT_LOCK" 2>&1)" && [ -e "$KWT_LOCK" ]; then
            reap_failed=true
            # Once per op, whenever the first failure comes: a lock that becomes abandoned mid-wait warns too.
            [ "$reap_warned" = true ] || { echo "Warning: the abandoned lock could not be removed: $(printf '%s' "$reap_err" | head -2 | tr '\n' ' ')" >&2; reap_warned=true; }
            reap_err="${reap_err:-rm -rf failed}"
          else
            reap_err=""
          fi
        fi
        rmdir "${KWT_LOCK}.reap" 2>/dev/null || rm -rf "${KWT_LOCK}.reap" 2>/dev/null || true
        [ "$reap_failed" = true ] || continue
      fi
      # The claim is held: a reap in flight, or a claim LEAKED by a crashed reaper. Never
      # `continue` here (a busy-spin): clear a claim older than KWT_REAP_STALE and fall through
      # to the bounded wait. Clearing a live reaper's claim is harmless; it re-confirms first.
      if [ -d "${KWT_LOCK}.reap" ]; then
        local reap_age
        reap_age=$(( $(date +%s) - $(kwt__mtime "${KWT_LOCK}.reap") ))
        if [ "$reap_age" -ge "$KWT_REAP_STALE" ]; then
          echo "Warning: orphaned reap claim at ${KWT_LOCK}.reap (${reap_age}s old) — clearing it." >&2
          rm -rf "${KWT_LOCK}.reap" 2>/dev/null || true
        fi
      fi
    else
      # Not abandoned now. If a live holder holds it, a failed reap read earlier is about a lock that is gone (removed by hand, then
      # made again by a live op). A lock that only reads too young is not cleared by this (kwt__lock_live_holder says why).
      [ "$(kwt__lock_live_holder)" != "yes" ] || reap_failed=false
    fi

    if [ "$waited" -ge "$KWT_LOCK_WAIT" ]; then
      # NAME THE HOLDER from the info file (contracts/kanban-worktree.md § 3). An absent or
      # unreadable info file is reported as that, not as blanks.
      local h_pid h_host h_epoch h_age="" h_mt h_detail h_next
      h_pid="$(sed -n 's/^pid=//p'   "$KWT_LOCK/info" 2>/dev/null | head -1 || true)"
      h_host="$(sed -n 's/^host=//p' "$KWT_LOCK/info" 2>/dev/null | head -1 || true)"
      h_epoch="$(sed -n 's/^epoch=//p' "$KWT_LOCK/info" 2>/dev/null | head -1 || true)"
      if [ -n "$h_epoch" ] && [ -z "${h_epoch//[0-9]/}" ]; then
        h_age=$(( $(date +%s) - h_epoch ))
      else
        # No number to read: the age the reaper uses, the lock directory's own time (kwt__lock_abandoned).
        h_mt="$(kwt__mtime "$KWT_LOCK")"; [ "$reap_failed" != true ] || h_mt="${reap_mt:-$h_mt}"
        if [ -n "$h_mt" ] && [ -z "${h_mt//[0-9]/}" ] && [ "$h_mt" -gt 0 ]; then h_age=$(( $(date +%s) - h_mt )); fi
      fi
      h_detail="$(
        if [ -n "$h_pid" ] || [ -n "$h_host" ]; then
          if [ -n "$h_epoch" ] && [ -z "${h_epoch//[0-9]/}" ]; then
            echo "       Holder: pid ${h_pid:-<unrecorded>} on host ${h_host:-<unrecorded>}, held for ${h_age}s."
          else
            echo "       Holder: pid ${h_pid:-<unrecorded>} on host ${h_host:-<unrecorded>}; its epoch '${h_epoch:-<empty>}' is not a number, so its age is the lock directory's: ${h_age:-unknown}${h_age:+s}."
          fi
          echo "       If that host is this one, check it (the operator's act: file it through ./scripts/ask.sh and carry on):  ps -p ${h_pid:-<pid>}"
        else
          echo "       Holder: UNRECORDED — $KWT_LOCK/info is absent or unreadable, which usually means a"
          echo "       holder died between creating the lock and stamping it. The staleness reaper clears"
          echo "       such a lock only by AGE (${KWT_LOCK_STALE}s), because there is no pid to probe: it was"
          echo "       created ${h_age:-<unknown>}${h_age:+s} ago, by the lock directory's time."
        fi
      )"
      if [ "$reap_failed" = true ] && [ "$(kwt__lock_live_holder)" != "yes" ]; then
        # The reaper read the lock as abandoned and could not remove it, and no live holder holds it now: there is no holder to wait
        # for or to check. Re-read here, so a lock a live op made again since the failed reap is never called abandoned.
        # kit-route: rm -rf => the operator's act, named so in this Next:
        h_next="Next: the lock is abandoned (its holder is gone$([ -n "$h_pid$h_host" ] || printf ', and it records no holder'); ${h_age:-its age unknown}${h_age:+s old}), yet the reaper did not remove it: $(printf '%s' "$reap_err" | head -1). A permission or a read-only filesystem stops the removal. Remove it (the operator's act: file it through ./scripts/ask.sh and carry on) and re-run this same command:  rm -rf $(kwt__sq "$KWT_LOCK")"
      elif [ -n "$h_age" ] && [ "$h_age" -gt "$KWT_LOCK_STALE" ]; then
        # kit-route: rm -rf => the operator's act, named so in this Next:
        h_next="Next: the lock is ${h_age}s old, longer than a kanban op runs (${KWT_LOCK_STALE}s), and its holder is not provably gone. Check the holder on ${h_host:-its host} (the operator's act: file it through ./scripts/ask.sh and carry on):  ps -p ${h_pid:-<pid>} -o pid,lstart,command  If that is not a kit script still running, remove the lock (the operator's act: file it through ./scripts/ask.sh and carry on) and re-run this same command:  rm -rf $(kwt__sq "$KWT_LOCK")"
      else
        h_next="Next: wait for the holder's op to finish, then re-run this same command. A holder that has died is reaped by the next attempt (an unrecorded or other-host lock after ${KWT_LOCK_STALE}s), so leave $KWT_LOCK alone. If it is still held after several attempts, the holder is a live op: ask whose it is and how long it runs (./scripts/ask.sh --role <role> \"<question>\" --default \"wait for the holder, then re-run\")."
      fi
      kit_refuse 1 kanban-lock-held \
        "Error: another kanban op holds the lock at $KWT_LOCK (waited ${KWT_LOCK_WAIT}s)." \
        "$h_detail" \
        "$h_next"
    fi
    sleep 1
    waited=$(( waited + 1 ))
  done
}

# kwt__rebase_is_ours <git dir> — a rebase is open in $KWT and it is rebasing this op's own commit: the commit it started
# from is KWT_UNPUSHED, descends from it, or carries the same change (a retry that already rebased it once). A rebase a
# person started by hand over something else is not. Limit: a person's hand rebase of this op's own commit, opened
# between its commit and its push, has the same orig-head as the retry's and is aborted with it.
kwt__rebase_is_ours() {
  local gd="$1" f orig="" mine
  for f in "$gd/rebase-merge/orig-head" "$gd/rebase-apply/orig-head"; do
    [ -f "$f" ] && { orig="$(cat "$f" 2>/dev/null || true)"; break; }
  done
  [ -n "$orig" ] && [ -n "${KWT_UNPUSHED:-}" ] || return 1   # return-class: predicate
  [ "$orig" = "$KWT_UNPUSHED" ] && return 0
  git -C "$KWT" merge-base --is-ancestor "$KWT_UNPUSHED" "$orig" 2>/dev/null && return 0
  mine="$(kwt_patch_id "$KWT" "$KWT_UNPUSHED^" "$KWT_UNPUSHED" || true)"
  [ -n "$mine" ] && [ "$mine" = "$(kwt_patch_id "$KWT" "$orig^" "$orig" || true)" ] && kwt_same_change "$KWT" "$KWT_UNPUSHED^" "$KWT_UNPUSHED" "$orig"
}

# kwt_patch_id <repo> <from> <to> — the change's patch id, a first look only: git leaves blanks and line numbers out of it, and reads a line
# as far as its first NUL, so each NUL is made another byte. `diff-tree` runs no diff program or converter, and obeys no diff setting but these.
kwt_patch_id() {
  GIT_DIFF_OPTS="" git -C "$1" -c diff.suppressBlankEmpty=false diff-tree -p --text --ignore-submodules=none "$2" "$3" 2>/dev/null \
    | LC_ALL=C tr '\000' '\001' | git patch-id --stable 2>/dev/null | cut -d' ' -f1
}

# kwt_same_change <repo> <from> <to> <commit> — true only where <commit> is the change <from>..<to>, byte for byte and at its place: git's
# three-way merge of that change into <commit>'s parent gives <commit>'s own tree. It works in an index and a directory of its own, and anything
# that stops it answers no. Never act on an equal patch id without it: what hangs on the answer drops or deletes commits.
kwt_same_change() (
  par="$(git -C "$1" rev-parse --verify --quiet "$4^")" && tree="$(git -C "$1" rev-parse --verify --quiet "$4^{tree}")" \
    && GIT_DIR="$(git -C "$1" rev-parse --absolute-git-dir)" && tmp="$(mktemp -d "${TMPDIR:-/tmp}/kit-same-change.XXXXXX")" \
    && trap 'rm -rf "$tmp"' EXIT && export GIT_DIR GIT_WORK_TREE="$tmp/tree" GIT_INDEX_FILE="$tmp/index" \
    && mkdir "$tmp/tree" && cd "$tmp/tree" && git read-tree -i -m --aggressive "$2" "$par" "$3" \
    && git merge-index -o git-merge-one-file -a && [ "$(git write-tree)" = "$tree" ]
) >/dev/null 2>&1

kwt_unlock() {
  # Local git only below, so ignoring signals here cannot hang: a second one must not skip the text or the lock removal.
  # Put back at the end when this op still runs on (finish-pr.sh unlocks, then goes on).
  local _kwt_rearm=false
  [ "$KWT_LOCK_HELD" = "true" ] && _kwt_rearm=true
  trap '' TERM HUP INT
  # A signal runs its trap as soon as the git command it interrupted returns, which can be before the retry's own
  # `git rebase --abort`: a rebase this op started is aborted here, so the Next below can run. Never one that was
  # already open when the op began (KWT_REBASE_OURS), nor one a person started by hand over another commit: they may be resolving it.
  local _kwt_gd="" _kwt_midrebase=false
  if [ "$KWT_LOCK_HELD" = "true" ] && [ -n "${KWT:-}" ]; then
    _kwt_gd="$(git -C "$KWT" rev-parse --absolute-git-dir 2>/dev/null || true)"
    if [ "$KWT_REBASE_OURS" = "true" ] && [ -n "$_kwt_gd" ] && kwt__rebase_is_ours "$_kwt_gd"; then
      git -C "$KWT" rebase --abort >/dev/null 2>&1 || true
    fi
    if [ -n "$_kwt_gd" ] && { [ -d "$_kwt_gd/rebase-merge" ] || [ -d "$_kwt_gd/rebase-apply" ]; }; then _kwt_midrebase=true; fi
  fi
  # An op ended INSIDE `git commit` (kwt_commit): the commit may exist while KWT_UNPUSHED, set after the command returns,
  # is not. HEAD moved since kwt_commit began and is not on the remote's ref: the commit exists and is unpushed.
  if [ -z "$KWT_UNPUSHED" ] && [ -n "$KWT_COMMITTING_FROM" ] && [ "$KWT_LOCK_HELD" = "true" ] && [ -n "${KWT:-}" ]; then
    local _kwt_now
    _kwt_now="$(git -C "$KWT" rev-parse HEAD 2>/dev/null || true)"
    if [ -n "$_kwt_now" ] && [ "$_kwt_now" != "$KWT_COMMITTING_FROM" ] \
       && ! git -C "$KWT" merge-base --is-ancestor "$_kwt_now" "refs/remotes/$KWT_REMOTE/${DEFAULT_BRANCH:-}" 2>/dev/null; then
      KWT_UNPUSHED="$_kwt_now"
      kwt__pending_record "$_kwt_now" "$KWT_COMMITTING_FROM"
    fi
  fi
  KWT_COMMITTING_FROM=""
  # AN OP ENDED BEFORE ITS COMMIT PUTS THE BOARD WORKTREE BACK (a move is all-or-nothing: contracts/board-mover.md § 2). Its own sync
  # left the worktree clean under this lock, so anything uncommitted in it now is this op's half-written change (a staged `git mv`, an
  # appended Activity line, a copied path), which the next op would refuse over. Never state the op found: a sync that refused over it
  # never set KWT_CLEAN_AT_SYNC. Never while a rebase is stopped. After a commit nothing is uncommitted and this does nothing.
  # Limit: a hand edit made in the board worktree while the op ran is dropped with it, and a card the mover moved with a plain `mv`
  # (an untracked one) is not put back, since a reset restores tracked paths only.
  if [ "$KWT_LOCK_HELD" = "true" ] && [ "$KWT_CLEAN_AT_SYNC" = "true" ] && [ "$_kwt_midrebase" = "false" ] && [ -n "${KWT:-}" ]; then
    local _kwt_left
    _kwt_left="$(git -C "$KWT" -c core.quotePath=off status --porcelain --untracked-files=no 2>/dev/null || true)"
    if [ -n "$_kwt_left" ]; then
      if git -C "$KWT" reset -q --hard HEAD >/dev/null 2>&1; then
        echo "Note: this op ended before its commit; the kanban worktree is put back as its sync left it, and its own uncommitted change is dropped: $(printf '%s' "$_kwt_left" | tr '\n' ';' | cut -c1-300)" >&2
      else
        echo "Warning: this op ended before its commit and could not put the kanban worktree back; the next board op refuses over its uncommitted change (kanban-sync-dirty), whose Next names --discard-dirty." >&2
      fi
    fi
  fi
  KWT_CLEAN_AT_SYNC=false
  # The op ended with its commit made and no push landed: killed between the two. kwt_finalize
  # reports its own failures and clears this first, so what reaches here was cut off. The same signal can land after a
  # push that succeeded and before kwt_finalize clears it. The remote's tracking ref, which that push updated, then holds
  # the commit; it is not re-read from the remote here, so the text says only that. Never while a rebase is still stopped:
  # HEAD is then the remote's tip, not this op's commit.
  if [ -n "$KWT_UNPUSHED" ] && [ "$_kwt_midrebase" = "false" ] && git -C "$KWT" merge-base --is-ancestor HEAD "refs/remotes/$KWT_REMOTE/${DEFAULT_BRANCH:-}" 2>/dev/null; then
    {
      echo "Note: this op was ended by a signal after its push to $KWT_REMOTE/${DEFAULT_BRANCH:-} returned success: $KWT_REMOTE/${DEFAULT_BRANCH:-}, as this clone last saw it, holds its commit ($(git -C "$KWT" rev-parse --short HEAD 2>/dev/null || echo "$KWT_UNPUSHED")). The next board op re-reads it from the remote."
      echo "      What the op did after its push did not run: the read-back of the trunk and the main checkout's catch-up; then, per script, finish-pr.sh's branch deletion and its move to qa_complete; the progress record and the \"Published:\" line of move-issue.sh and register-commit.sh (register-commit.sh also its notes on your checkout's copies and its landed-hash log); archive.sh's \"Published:\" line and summary."
      echo "Next: ./scripts/check-board.sh shows whether the board is left undone; the progress record lives outside the board, and one that never ran stays missing."
      if [ "$(git -C "$MAIN_ROOT" symbolic-ref --short HEAD 2>/dev/null || true)" = "${DEFAULT_BRANCH:-}" ]; then
        echo "      From the main checkout, bring it up to the trunk:"
      else
        echo "      The main checkout sits on another branch; once it is back on ${DEFAULT_BRANCH:-the trunk}, bring it up to the trunk from there:"
      fi
      echo "         git pull --ff-only $KWT_REMOTE ${DEFAULT_BRANCH:-}"
      # kit-route: git -C '$MAIN_ROOT' => the operator's act, named so on this line
      echo "      For finish-pr.sh, do not run it again (nothing is left to merge): delete the landed branch, locally and on the remote (the operator's act: file it through ./scripts/ask.sh and carry on; git -C '$MAIN_ROOT' branch -D <branch>; git -C '$MAIN_ROOT' push $KWT_REMOTE --delete <branch> --force-with-lease=<branch>:<the branch tip that landed>, which git refuses where the remote branch holds anything else: read it then, and name its tip there if nothing on it is wanted), then run move-issue.sh <id> qa_complete --landed-at <the sha above> --role <role> --note '<what the review found>'."
    } >&2
    KWT_UNPUSHED=""; KWT_UNPUSHED_LANDING=false
  fi
  if [ -n "$KWT_UNPUSHED" ]; then
    {
      echo "Error: this op ended after its commit ($(git -C "$KWT" rev-parse --short HEAD 2>/dev/null || echo "$KWT_UNPUSHED")) in the kanban worktree, while its push was still to run or in flight."
      local _kwt_under=""
      [ "$KWT_UNPUSHED_LANDING" = true ] || _kwt_under="$(kwt__landings_past)"
      if [ "$KWT_UNPUSHED_LANDING" = true ] || [ -n "$_kwt_under" ]; then
        echo "       The push may or may not have landed on $KWT_REMOTE."
        kwt__landing_left_next "$_kwt_under"
      else
        echo "       The push may or may not have landed on $KWT_REMOTE. If it did not, the next kanban op's sync publishes it as this op made it (this op recorded it), or REFUSES over it when that push is refused or conflicts."
        echo "Next: run these (the operator's act: file it through ./scripts/ask.sh and carry on); they are safe whether or not the push landed (a rebase that conflicts: resolve, git rebase --continue):"
        kwt__publish_next
      fi
    } >&2
    KWT_UNPUSHED=""; KWT_UNPUSHED_LANDING=false
  fi
  if [ "$KWT_LOCK_HELD" = "true" ]; then
    rm -rf "$KWT_LOCK" 2>/dev/null || true
    KWT_LOCK_HELD=false
  fi
  if [ "$_kwt_rearm" = "true" ]; then
    trap 'exit 143' TERM
    trap 'exit 129' HUP
    trap 'exit 130' INT
  fi
}

# kwt__registered — true when $KWT is a linked worktree of this repository. By file, not by the path git lists: a symbolic link at the project's old path keeps that one alive.
kwt__registered() {
  [ -f "$KWT/.git" ] && [ "$(git -C "$KWT" rev-parse --git-common-dir 2>/dev/null)" -ef "$(git -C "$MAIN_ROOT" rev-parse --absolute-git-dir 2>/dev/null)" ]
}
# kwt__relink_moved — after the project folder was renamed or moved, $KWT is on disk and its .git file names a git directory that is gone:
# the two are linked again, with the commits and changes it holds. A .git file whose git directory still exists in another repository (a
# copied project folder) is left alone. What it cannot link is left as it was, for the refusal below.
# Not `git worktree repair`: it re-points every worktree in the registry, and a copied project's registry still lists the original's.
kwt__relink_moved() {
  local gd adm old
  [ -f "$KWT/.git" ] || return 0
  gd="$(sed -n 's/^gitdir: //p' "$KWT/.git" 2>/dev/null || true)"
  adm="$(git -C "$MAIN_ROOT" rev-parse --absolute-git-dir 2>/dev/null)/worktrees/${gd##*/}"
  # A .git file that already names $adm is this function's own first half, left by a kill: it is finished.
  case "$gd" in "$adm") ;; /*) [ ! -e "$gd" ] || return 0 ;; *) return 0 ;; esac
  old="$(cat "$adm/gitdir" 2>/dev/null || true)"
  case "$old" in */"${KWT##*/}/.git") [ ! -e "$old" ] || return 0 ;; *) return 0 ;; esac
  # Each side is written whole or not at all (a rename).
  { printf 'gitdir: %s\n' "$adm" > "$adm/kit-relink" && mv -f "$adm/kit-relink" "$KWT/.git" \
    && printf '%s\n' "$KWT/.git" > "$adm/kit-relink" && mv -f "$adm/kit-relink" "$adm/gitdir"; } 2>/dev/null || true
  if kwt__registered && git -C "$KWT" rev-parse --verify --quiet HEAD >/dev/null 2>&1; then
    echo "Note: the project folder was renamed or moved since the last board op; the board worktree is linked to it again, with the commits and changes it held. Any other worktree inside the folder needs  git worktree repair <its path>  before the next landing (never in a copy whose original is still there: it takes the original's worktrees)." >&2
  fi
}
# kwt__lost_commit — "<HEAD> <path>" of the first registered board worktree whose folder is gone and whose HEAD no ref holds, else nothing.
kwt__lost_commit() {
  local h w
  while read -r h w; do
    [ -n "$h" ] && git -C "$MAIN_ROOT" cat-file -e "$h^{commit}" 2>/dev/null || continue
    [ -z "$(git -C "$MAIN_ROOT" for-each-ref --count=1 --contains "$h" 2>/dev/null)" ] || continue
    printf '%s %s\n' "$h" "$w"
    return 0
  done <<< "$(git -C "$MAIN_ROOT" worktree list --porcelain 2>/dev/null | awk -v b="/${KWT##*/}" '/^worktree /{ w = substr($0, 10); h = "" } /^HEAD /{ h = $2 }
    /^prunable/ && h != "" && substr(w, length(w) - length(b) + 1) == b { print h, w }')"
}
# kwt__drop_deleted — drop the registration of each worktree whose folder, inside $MAIN_ROOT, was deleted by hand: it holds its branch, which git then
# refuses to switch to, check out or delete. Left alone: a folder that is there, an empty one made again too; one behind a link to a disk that is
# away; a path outside $MAIN_ROOT, which is where a renamed project's own worktrees are listed, or one whose place under $MAIN_ROOT holds a worktree (it moved with the project), for `git worktree repair`; a HEAD no ref
# holds, which the registration alone keeps; a locked one, which git refuses to remove. By -ef, not by name: a link or another case names the same folder.
# None goes while $KWT's own registration names a gone folder (a worktree moved into its place): it may be the one $KWT stands on.
kwt__drop_deleted() {
  local l w="" h up
  while IFS= read -r l; do
    case "$l" in "worktree "*) w="${l#worktree }"; continue ;; "HEAD "*) h="${l#HEAD }" ;; *) continue ;; esac
    [ ! -e "$w" ] || continue
    up="$w"
    while [ -n "$up" ] && ! [ "$up" -ef "$MAIN_ROOT" ]; do
      case "$up" in */*) up="${up%/*}" ;; *) up="" ;; esac
      [ ! -e "$MAIN_ROOT${w#"$up"}/.git" ] || up=""
      [ ! -L "$up" ] || [ -e "$up" ] || up=""
    done
    [ -n "$up" ] && [ -n "$(git -C "$MAIN_ROOT" for-each-ref --count=1 --contains "$h" 2>/dev/null)" ] || continue
    ( cd "$(git -C "$KWT" rev-parse --absolute-git-dir)" && [ -e "$(cat gitdir)" ] ) 2>/dev/null || return 0
    git -C "$MAIN_ROOT" worktree remove "$w" >/dev/null 2>&1 || true
  done <<< "$(git -C "$MAIN_ROOT" worktree list --porcelain 2>/dev/null)"
}

# ---------------------------------------------------------------------------
# Bootstrap: ensure $KWT is a registered worktree. Idempotent: a sound one is
# reused. Created DETACHED at the trunk's tip.
# ---------------------------------------------------------------------------
kwt_bootstrap() {
  # Prune only to make the board worktree again: one removed by hand stays registered (prunable), which blocks `worktree add`. Beside a sound
  # one a prune would also drop the registrations `git worktree repair` can still use after a rename, so only a deleted worktree's goes. A leftover
  # directory with no registration (e.g. partial create) blocks `worktree add` too: bail rather than clobber.
  # The registration holds the only reference to a commit the board worktree never published, so a renamed or moved project
  # folder is re-linked first, and no prune runs while it would drop such a commit: each run then refuses the same way.
  local _kwt_lost _kwt_aside=""
  kwt__relink_moved
  if kwt__registered; then
    kwt__drop_deleted
    kwt__ensure_detached  # detach-by-construction, not assumed.
    return $?   # return-class: relay
  fi
  _kwt_lost="$(kwt__lost_commit)"
  if [ -e "$KWT" ]; then
    # kit-route: mv => the operator's act, named so on this line
    _kwt_aside="It goes inside the git directory, where git status does not list it and a blanket add cannot carry it into a commit (the operator's act: file it through ./scripts/ask.sh and carry on):  mv $(kwt__sq "$KWT") $(kwt__sq "$(git -C "$MAIN_ROOT" rev-parse --absolute-git-dir 2>/dev/null || echo "$MAIN_ROOT/.git")/kanban-wt.stale-$(date +%Y%m%d%H%M%S)")"
  fi
  if [ -n "$_kwt_lost" ]; then
    local _kwt_h="${_kwt_lost%% *}" _kwt_p="${_kwt_lost#* }" _kwt_state
    if [ -n "$_kwt_aside" ]; then
      _kwt_state="$KWT exists but is not a registered worktree, and the board worktree git has registered, $_kwt_p, has no folder"
      _kwt_aside="      Then look at what the folder holds (ls -a '$KWT') and move it aside. $_kwt_aside"
    else
      _kwt_state="the board worktree git has registered, $_kwt_p, has no folder"
    fi
    # kit-route: git branch kanban-wt-rescue => the operator's act, named so in this Next:
    # kit-route: git worktree prune => the operator's act, named so in this Next:
    kit_refuse 1 kanban-wt-unregistered \
      "Error: $_kwt_state (a renamed, moved or deleted folder). Its HEAD $_kwt_h is a commit no branch or remote holds: a board change that was never published. NOTHING WAS CHANGED, and that registration is all that keeps the commit." \
      "Next: keep the commit first (the operator's act: file it through ./scripts/ask.sh and carry on):  git branch kanban-wt-rescue-${_kwt_h:0:9} $_kwt_h" \
      ${_kwt_aside:+"$_kwt_aside"} \
      "      Then re-run, which makes the board worktree again. It does not publish that commit: read it (git show $_kwt_h) and run the command that made it again. To drop the commit instead of keeping it, the operator's act is  git worktree prune"
  fi
  git -C "$MAIN_ROOT" worktree prune 2>/dev/null || true
  if [ -e "$KWT" ]; then
    kit_refuse 1 kanban-wt-unregistered \
      "Error: $KWT exists but is not a registered worktree." \
      "Next: look at what it holds (ls -a '$KWT'), then move it aside, which loses nothing it still holds, and re-run, which recreates it as the board worktree. $_kwt_aside"
  fi

  if ! git -C "$MAIN_ROOT" worktree add --detach "$KWT" "$DEFAULT_BRANCH" --quiet 2>/dev/null; then
    # Fallback: the trunk may not exist locally yet; try <remote>/<trunk>.
    if ! git -C "$MAIN_ROOT" worktree add --detach "$KWT" "refs/remotes/$KWT_REMOTE/$DEFAULT_BRANCH" --quiet 2>/dev/null; then
      # kit-route: git remote set-head => the operator's act, named so in this Next:
      kit_refuse 1 kanban-wt-bootstrap-failed \
        "Error: failed to bootstrap kanban worktree at $KWT." \
        "       Neither '$DEFAULT_BRANCH' nor '$KWT_REMOTE/$DEFAULT_BRANCH' could be checked out." \
        "Next: fetch the trunk, the operator's act ($(kit_trunk_fetch "$MAIN_ROOT" "$KWT_REMOTE" "$DEFAULT_BRANCH")) and re-run. If git worktree list shows $KWT as locked, its folder was deleted under a lock: run  git worktree unlock $(kwt__sq "$KWT")  and re-run. If '$DEFAULT_BRANCH' is not your trunk, the trunk warning earlier in this run says how it was chosen; fetching yours and setting it with  $(kit_trunk_fetch "$MAIN_ROOT" "$KWT_REMOTE" "<your-trunk>") && git remote set-head $KWT_REMOTE <your-trunk>  is the operator's act too: file it through ./scripts/ask.sh and carry on; then re-run."
    fi
  fi
  return 0
}

# ---------------------------------------------------------------------------
# Detach-by-construction (see DETACHED in the header): checked on every op, never assumed.
#
# - Already detached → no-op.
# - Attached + dirty (uncommitted TRACKED changes) → REFUSE: a detach would carry them across a
#   HEAD move on a shared board worktree.
# - Attached + commits the remote lacks, or no remote counterpart → REFUSE (below).
# - Attached + clean → `git switch --detach` onto the same commit, and say so.
# ---------------------------------------------------------------------------
kwt__ensure_detached() {
  local branch
  branch="$(git -C "$KWT" symbolic-ref -q --short HEAD 2>/dev/null || true)"
  if [ -z "$branch" ]; then
    return 0  # already detached
  fi

  local dirty untracked detail
  dirty="$(git -C "$KWT" -c core.quotePath=off status --porcelain --untracked-files=no 2>/dev/null || true)"
  if [ -n "$dirty" ] && [ "$KWT_DISCARD_DIRTY" != "true" ]; then
    detail="$(
      echo "       uncommitted tracked changes — refusing to repair it while they're there."
      echo "       Worktree: $KWT"
      echo ""
      echo "  Uncommitted changes:"
      echo "$dirty" | sed 's/^/    /'
      # Untracked files are listed as CONTEXT, not refused on: the refusal is scoped to what
      # `reset --hard` destroys, but untracked files accumulate and the remedy below would
      # commit them.
      untracked="$(git -C "$KWT" -c core.quotePath=off ls-files --others --exclude-standard 2>/dev/null || true)"
      if [ -n "$untracked" ]; then
        echo ""
        echo "  ALSO PRESENT, untracked — NOT what the refusal above is about, and NOT destroyed by a"
        echo "  reset: these survive every board move and accumulate. A blanket 'add -A' would commit"
        echo "  them to the trunk:"
        echo "$untracked" | sed 's/^/    /'
      fi
    )"
    # kit-route: git -C '$KWT' => the operator's act, named so in this Next:
    kit_refuse 1 kanban-wt-attached-dirty \
      "Error: the kanban worktree ($KWT) is ATTACHED to '$branch' (not detached) AND holds" \
      "$detail" \
      "Next: read the changes above first. A board op leaves uncommitted changes here only when it failed mid-write, so changes you did not see an op fail on are not an op's: ask (./scripts/ask.sh --role <role> \"<question>\" --default \"leave them and stop\")." \
      "      If you saw an op fail mid-write and these are its changes, resolve by hand (the operator's act: file it through ./scripts/ask.sh and carry on), then re-run. Keep them — commit AND push, which publishes them to $KWT_REMOTE/$branch for everyone, unchecked:" \
      "        git -C '$KWT' add -- progress/ && git -C '$KWT' commit -m '…' && git -C '$KWT' push $KWT_REMOTE HEAD:$branch" \
      "        (SCOPED TO progress/ ON PURPOSE. This worktree sits ON the trunk and pushes TO the" \
      "         trunk, so 'add -A' here commits everything in it, including anything you or a" \
      "         command materialised in it, straight to $branch with nothing in between.)" \
      "      A path listed above that is NOT under progress/ was left staged by a landing cut short (code) or by a register-commit.sh cut short (a register, PROJECT.md or other metadata): that commit would not take it, and the next op would refuse again. Once you see it is only that op's, whose branch or own checkout still holds the work, set it aside and run that op again:  git -C '$KWT' reset --hard HEAD" \
      "      Or set them aside, recoverable with  git -C '$KWT' stash pop:  git -C '$KWT' stash push"
  fi

  # ── BEFORE DETACHING: commits on the attached branch that the remote lacks would be left
  #    reachable only from a local ref no board check reads and no sync updates. Refuse, and
  #    refuse separately when the branch has no remote counterpart: "there are unpublished
  #    commits" and "I cannot tell" are different claims.
  if ! git -C "$KWT" rev-parse --verify --quiet "$KWT_REMOTE/$branch" >/dev/null 2>&1; then
    detail="$(
      echo "       not exist — so whether '$branch' holds anything unpublished CANNOT BE DETERMINED."
      echo "       Detaching would land HEAD on the same commit, but this repair will not report"
      echo "       'nothing else changed' on a state it could not read."
      echo "       Worktree: $KWT"
      echo ""
      echo "  Its last commits (commit, author, subject), for you to judge:"
      git -C "$KWT" log --format='%h %an %s' -n 5 "refs/heads/$branch" 2>/dev/null | sed 's/^/    /'
    )"
    # kit-route: git -C '$KWT' => the operator's act, named so in this Next:
    kit_refuse 1 kanban-wt-attached-no-remote \
      "Error: the kanban worktree ($KWT) is ATTACHED to '$branch', and $KWT_REMOTE/$branch does" \
      "$detail" \
      "Next: give the branch a remote counterpart (the first command), or detach and abandon the attachment as it is (the second), by hand (the operator's act: file it through ./scripts/ask.sh and carry on), then re-run:" \
      "        git -C '$KWT' push -u $KWT_REMOTE '$branch'" \
      "        git -C '$KWT' switch --detach"
  fi

  local unpub
  unpub="$(git -C "$KWT" log --format='%h %an %s' "$KWT_REMOTE/$branch..refs/heads/$branch" 2>/dev/null || true)"
  if [ -n "$unpub" ]; then
    detail="$(
      echo "       that $KWT_REMOTE does not have. Detaching would leave them reachable only from a"
      echo "       local branch ref that no board check reads and the next sync does not update —"
      echo "       the orphaned-sibling state, recoverable afterwards only from 'git reflog --all'."
      echo "       Worktree: $KWT"
      echo ""
      echo "  Unpublished on '$branch' (commit, author, subject):"
      echo "$unpub" | sed 's/^/    /'
    )"
    # kit-route: git -C '$KWT' => the operator's act, named so in this Next:
    kit_refuse 1 kanban-wt-attached-unpublished \
      "Error: the kanban worktree ($KWT) is ATTACHED to '$branch', and '$branch' carries commit(s)" \
      "$detail" \
      "Next: read each commit above first. A board op detaches this worktree before it commits and never commits on an attached branch, so these commits were made by hand, or another author's work reached this branch: publish none of them and abandon none of them, and ask (./scripts/ask.sh --role <role> \"<question>\" --default \"leave them and stop\")." \
      "      If the person who made them says to publish (the operator's act: file it through ./scripts/ask.sh and carry on), the push below publishes ALL of them to $KWT_REMOTE/$branch for everyone, as they were made, with none of the checks the tool that makes such a commit runs; then re-run:" \
      "        git -C '$KWT' push $KWT_REMOTE '$branch':$branch"
  fi

  # With no target, `git switch --detach` detaches at the current commit: it moves no commits
  # and touches no tracked file.
  if git -C "$KWT" switch --detach --quiet 2>/dev/null; then
    echo "Repaired: the kanban worktree ($KWT) was attached to '$branch' — detached it (git switch --detach), landing back on the same commit. Nothing was left unpublished: that was CHECKED above, not assumed." >&2
    return 0
  fi

  echo "Error: the kanban worktree ($KWT) is attached to '$branch' and could not be detached." >&2
  return 1   # return-class: internal
}

# ---------------------------------------------------------------------------
# The record of an op's own commit. kwt_commit appends one line to <the board worktree's own git directory>/kit-pending once the commit exists:
# the commit, the commit it was made on, the op's pid, its script, the remote and the trunk it was made against, and the subject, tab-separated; a landing's
# squash (finish-pr.sh's) carries three more, `landing`, then the issue, the branch and the sha the landing read, which kwt__publish_recorded, kwt_finalize,
# kwt_unlock and the unpushed refusal read so that no route rebases it. The file is untracked state beside the worktree's
# HEAD, outside the dirty guard, and goes with the worktree. A commit's sha is a content address, so a line names exactly that commit: a commit a person
# made by hand under the same subject is none of them, and a line made for another remote or trunk is not this worktree's to publish. kwt_sync reads it to tell a commit an op of this tool made and failed to publish from any other
# commit past the trunk; nothing else reads it. A line is dropped once its commit is no longer past <remote>/<trunk> (published, or discarded by the
# operator). A record that is missing, unwritable or wrong is the refusal as it was, never an error.
# ---------------------------------------------------------------------------
kwt__pending_file() {
  local gd
  gd="$(git -C "$KWT" rev-parse --absolute-git-dir 2>/dev/null)" || return 1   # return-class: predicate
  [ -n "$gd" ] || return 1   # return-class: predicate
  printf '%s/kit-pending' "$gd"
}

# kwt__pending_record <commit> <the commit it was made on> — one line for the commit an op just made.
# A landing's line carries three more fields after the subject: `landing`, then KWT_RECORD_LANDING's issue, branch and read sha. A line
# without them (every other op's, and every line an older kit wrote) is an ordinary commit.
kwt__pending_record() {
  local f subj extra=""
  f="$(kwt__pending_file)" || return 0
  [ -z "${KWT_RECORD_LANDING:-}" ] || extra="$(printf '\tlanding\t%s' "$KWT_RECORD_LANDING")"
  subj="$(git -C "$KWT" log -1 --format=%s "$1" 2>/dev/null | tr '\t\r\n' '   ' || true)"
  if printf '%s\t%s\t%s\t%s\t%s\t%s\t%s%s\n' "$1" "$2" "$$" "${0##*/}" "${KWT_REMOTE:-}" "${DEFAULT_BRANCH:-}" "$subj" "$extra" >> "$f" 2>/dev/null; then
    [ -z "$extra" ] || KWT_UNPUSHED_LANDING=true
  fi
  return 0
}

# kwt__landings_past — one line per commit past <remote>/<trunk> (as last fetched) that the record marks a landing, oldest first:
# the commit, the issue, the branch and the read sha, tab-separated. Nothing when there is none or no record.
kwt__landings_past() {
  local f sha
  f="$(kwt__pending_file)" || return 0
  [ -s "$f" ] || return 0
  git -C "$KWT" log --reverse --format=%H "$KWT_REMOTE/$DEFAULT_BRANCH..HEAD" 2>/dev/null | while IFS= read -r sha; do
    [ -n "$sha" ] || continue
    awk -F'\t' -v s="$sha" -v r="$KWT_REMOTE" -v t="$DEFAULT_BRANCH" '$1 == s && $5 == r && $6 == t && $8 == "landing" { print $1 "\t" $9 "\t" $10 "\t" $11; exit }' "$f"
  done
  return 0
}

kwt__all_recorded() {  # 0 when every commit past <remote>/<trunk> is one a record line for this remote and trunk names
  local f sha
  f="$(kwt__pending_file)" || return 1   # return-class: predicate
  [ -s "$f" ] || return 1   # return-class: predicate
  while IFS= read -r sha; do
    [ -n "$sha" ] || continue
    awk -F'\t' -v s="$sha" -v r="$KWT_REMOTE" -v t="$DEFAULT_BRANCH" '$1 == s && $5 == r && $6 == t { f = 1 } END { exit !f }' "$f" || return 1   # return-class: predicate
  done <<< "$(git -C "$KWT" log --format=%H "$KWT_REMOTE/$DEFAULT_BRANCH..HEAD" 2>/dev/null)"
  return 0
}

# kwt__pending_prune — drop every line whose commit is not past <remote>/<trunk> now; the file goes when none is left. Called only after a fetch of that ref.
kwt__pending_prune() {
  local f keep tmp
  f="$(kwt__pending_file)" || return 0
  [ -f "$f" ] || return 0
  keep="$(git -C "$KWT" log --format=%H "$KWT_REMOTE/$DEFAULT_BRANCH..HEAD" 2>/dev/null)" || return 0
  if [ -z "$keep" ]; then rm -f "$f" 2>/dev/null || true; return 0; fi
  tmp="$f.new.$$"
  local line sha
  {
    while IFS= read -r line || [ -n "$line" ]; do
      sha="${line%%$'\t'*}"
      case $'\n'"$keep"$'\n' in *$'\n'"$sha"$'\n'*) printf '%s\n' "$line" ;; esac
    done < "$f"
  } > "$tmp" 2>/dev/null && mv -f "$tmp" "$f" 2>/dev/null || rm -f "$tmp" 2>/dev/null || true
  [ -s "$f" ] || rm -f "$f" 2>/dev/null || true
  return 0
}

# kwt__publish_recorded — when EVERY commit past <remote>/<trunk> is one a record line names, publish them as they were made (a fetch, a rebase that
# a lost race needs, a push: git_push_with_retry), read the ref back, say what was published, and return 0. Anything else returns 1 with the worktree as it
# was found: no record, a commit no line names (made by hand, or another author's), a push the remote refuses, a rebase that conflicts (git_push_with_retry
# aborts it), a ref that does not hold HEAD afterwards. It discards nothing: a failure puts HEAD back where it was found, and the only thing it moves is the push.
# THE ONE EXCEPTION IS A LANDING (a line kwt__pending_record marked): it is published only as the fast-forward its gate read (--no-rebase). When
# <remote>/<trunk> has moved, kwt__drop_stale_landings drops the landing's squash and its line, keeps every other commit, says so and names the re-run,
# and the rest is published as above; when the branch no longer holds what the landing read, it drops nothing, sets KWT_STALE_LANDING and this returns 1.
kwt__publish_recorded() {
  local f shas sha n=0 listed pre lands="" prc=0 pushed=false
  KWT_STALE_LANDING=""
  f="$(kwt__pending_file)" || return 1   # return-class: predicate
  [ -s "$f" ] || return 1   # return-class: predicate
  shas="$(git -C "$KWT" log --reverse --format=%H "$KWT_REMOTE/$DEFAULT_BRANCH..HEAD" 2>/dev/null)" || return 1   # return-class: predicate
  [ -n "$shas" ] || return 1   # return-class: predicate
  while IFS= read -r sha; do
    [ -n "$sha" ] || continue
    awk -F'\t' -v s="$sha" -v r="$KWT_REMOTE" -v t="$DEFAULT_BRANCH" '$1 == s && $5 == r && $6 == t { f = 1 } END { exit !f }' "$f" || return 1   # return-class: predicate
    if awk -F'\t' -v s="$sha" '$1 == s && $8 == "landing" { f = 1 } END { exit !f }' "$f"; then lands="$lands$sha"$'\n'; fi
    n=$((n + 1))
  done <<< "$shas"
  listed="$(git -C "$KWT" log --reverse --format='         %h %s' "$KWT_REMOTE/$DEFAULT_BRANCH..HEAD" 2>/dev/null || true)"
  pre="$(git -C "$KWT" rev-parse HEAD 2>/dev/null)" || return 1   # return-class: predicate
  if [ -n "$lands" ]; then
    if git -C "$KWT" merge-base --is-ancestor "$KWT_REMOTE/$DEFAULT_BRANCH" HEAD 2>/dev/null; then
      # The trunk has not moved: the fast-forward publishes the tree the gate read. A lost race (2) leaves HEAD as it was, and the trunk has moved.
      git_push_with_retry "$KWT" "$KWT_REMOTE" "$DEFAULT_BRANCH" --no-rebase >&2 || prc=$?
      case "$prc" in
        0) pushed=true ;;
        2) git -C "$KWT" fetch "$KWT_REMOTE" "$DEFAULT_BRANCH" --quiet 2>/dev/null || true ;;
        *) return 1 ;;   # return-class: predicate
      esac
    fi
    if [ "$pushed" = false ]; then
      kwt__drop_stale_landings "$f" "$lands" || return 1   # return-class: predicate
      shas="$(git -C "$KWT" log --reverse --format=%H "$KWT_REMOTE/$DEFAULT_BRANCH..HEAD" 2>/dev/null || true)"
      [ -n "$shas" ] || return 0
      n="$(printf '%s\n' "$shas" | grep -c .)"
      listed="$(git -C "$KWT" log --reverse --format='         %h %s' "$KWT_REMOTE/$DEFAULT_BRANCH..HEAD" 2>/dev/null || true)"
      pre="$(git -C "$KWT" rev-parse HEAD 2>/dev/null)" || return 1   # return-class: predicate
    fi
  fi
  # A retry that rebased the commits and was then refused leaves HEAD on the rebased ones, which no line names: put it back where it was found (the tree is clean here).
  if [ "$pushed" = false ] && ! git_push_with_retry "$KWT" "$KWT_REMOTE" "$DEFAULT_BRANCH" >&2; then
    [ "$(git -C "$KWT" rev-parse HEAD 2>/dev/null || true)" = "$pre" ] || git -C "$KWT" reset -q --hard "$pre" >/dev/null 2>&1 || true
    return 1   # return-class: predicate
  fi
  git -C "$KWT" fetch "$KWT_REMOTE" "$DEFAULT_BRANCH" --quiet 2>/dev/null || true
  if ! git -C "$KWT" merge-base --is-ancestor HEAD "$KWT_REMOTE/$DEFAULT_BRANCH" 2>/dev/null; then
    [ "$(git -C "$KWT" rev-parse HEAD 2>/dev/null || true)" = "$pre" ] || git -C "$KWT" reset -q --hard "$pre" >/dev/null 2>&1 || true
    return 1   # return-class: predicate
  fi
  {
    echo "Note: $n commit(s) an earlier op of this tool left in the kanban worktree, not on $KWT_REMOTE/$DEFAULT_BRANCH, were recorded when it made them; this sync published them as they were made and went on:"
    printf '%s\n' "$listed"
  } >&2
  return 0
}

# kwt__drop_stale_landings <record file> <landing shas, oldest first, one a line> — the trunk moved under unpublished landings: drop each squash
# and its record line, keep every other commit past <remote>/<trunk> (replayed in order, its line renamed to the new commit), print a Note naming
# each landing's re-run, and return 0. It is lossless only while the branch holds the work, so it first checks that each landing's read sha is
# reachable from its branch, as this clone has it or as it last fetched it; one that is not sets KWT_STALE_LANDING and returns 1 with nothing
# changed. A replay that conflicts puts HEAD back and returns 1 (the sync then refuses over the commits, as for any it cannot publish).
# kwt__landing_held <read sha> <branch> — 0 when <branch> holds the sha a landing read, as this clone has it or as it last fetched it. Read-only:
# the drop's check, and the dry run's reading of what the drop would do.
kwt__landing_held() {
  [ -n "$1" ] || return 1   # return-class: predicate
  git -C "$KWT" merge-base --is-ancestor "$1" "refs/heads/$2" 2>/dev/null \
    || git -C "$KWT" merge-base --is-ancestor "$1" "refs/remotes/$KWT_REMOTE/$2" 2>/dev/null
}

kwt__drop_stale_landings() {
  local f="$1" lands="$2" L iss br rd pre base c tmp map="" keep notes=""
  pre="$(git -C "$KWT" rev-parse HEAD 2>/dev/null)" || return 1   # return-class: predicate
  while IFS= read -r L; do
    [ -n "$L" ] || continue
    IFS=$'\t' read -r iss br rd <<< "$(awk -F'\t' -v s="$L" '$1 == s { print $9 "\t" $10 "\t" $11; exit }' "$f")"
    if ! kwt__landing_held "$rd" "$br"; then
      KWT_STALE_LANDING="$(printf '%s\t%s\t%s\t%s' "$L" "$iss" "$br" "$rd")"
      return 1   # return-class: predicate
    fi
    notes="$notes$(printf '%s\t%s\t%s\t%s' "$L" "$iss" "$br" "$rd")"$'\n'
  done <<< "$lands"
  base="$(git -C "$KWT" rev-parse "$(printf '%s\n' "$lands" | sed -n 1p)^" 2>/dev/null)" || return 1   # return-class: predicate
  keep="$(git -C "$KWT" rev-list --reverse "$base..$pre" 2>/dev/null)" || return 1   # return-class: predicate
  git -C "$KWT" reset -q --hard "$base" >/dev/null 2>&1 || return 1   # return-class: predicate
  while IFS= read -r c; do
    [ -n "$c" ] || continue
    case $'\n'"$lands" in *$'\n'"$c"$'\n'*) continue ;; esac
    if ! git -C "$KWT" cherry-pick --allow-empty "$c" >/dev/null 2>&1; then
      git -C "$KWT" cherry-pick --abort >/dev/null 2>&1 || true
      git -C "$KWT" reset -q --hard "$pre" >/dev/null 2>&1 || true
      return 1   # return-class: predicate
    fi
    map="$map$c=$(git -C "$KWT" rev-parse HEAD) "
  done <<< "$keep"
  tmp="$f.new.$$"
  # Space-separated, not one a line: an awk -v value may not hold a newline (BSD awk refuses it).
  if awk -F'\t' -v OFS='\t' -v lands="$(printf '%s' "$lands" | tr '\n' ' ')" -v map="$map" '
       BEGIN { n = split(lands, a, " "); for (i = 1; i <= n; i++) drop[a[i]] = 1
               m = split(map, b, " "); for (i = 1; i <= m; i++) if (split(b[i], kv, "=") == 2) to[kv[1]] = kv[2] }
       ($1 in drop) { next }
       ($1 in to) { $1 = to[$1] }
       { print }' "$f" > "$tmp" 2>/dev/null; then
    mv -f "$tmp" "$f" 2>/dev/null || rm -f "$tmp" 2>/dev/null || true
  else
    rm -f "$tmp" 2>/dev/null || true
  fi
  while IFS=$'\t' read -r L iss br rd; do
    [ -n "$L" ] || continue
    echo "Note: the landing of $iss ('$br', read at ${rd:0:9}) left its squash ${L:0:9} unpublished in the kanban worktree, and $KWT_REMOTE/$DEFAULT_BRANCH has moved since, so it is not the tree its gate read: this sync dropped the squash and its record ('$br' still holds the work) and kept every other commit. Re-run the landing, which gates it on the trunk as it is now: ./scripts/finish-pr.sh $iss" >&2
  done <<< "$notes"
  return 0
}

# ---------------------------------------------------------------------------
# Sync: make the detached worktree match <remote>/<trunk>, the source of truth, by reset --hard
# to the fetched tip. It REFUSES first over what that reset would destroy:
#   - uncommitted TRACKED changes (`status --porcelain -uno`: exactly what reset --hard destroys;
#     untracked files survive it). Opt out: KWT_DISCARD_DIRTY=true (--discard-dirty).
#   - commits not on <remote>/<trunk>. No opt-out: discarding a commit is a hand command. One exception to the refusal, never to the rule: when EVERY
#     such commit is one an op of this tool recorded (kwt__pending_record) the sync publishes them itself (kwt__publish_recorded) and goes on.
# ---------------------------------------------------------------------------
kwt_sync() {
  local detail
  # A rebase already open here is somebody's to finish, and the dirty guard below would misdescribe it.
  local _kwt_gd2; _kwt_gd2="$(git -C "$KWT" rev-parse --absolute-git-dir 2>/dev/null || true)"
  if [ -n "$_kwt_gd2" ] && { [ -d "$_kwt_gd2/rebase-merge" ] || [ -d "$_kwt_gd2/rebase-apply" ]; }; then
    # kit-route: git -C '$KWT' => the operator's act, named so in this Next:
    kit_refuse 1 kanban-sync-rebase-in-progress \
      "Error: a rebase is in progress in the kanban worktree — refusing to sync over it." \
      "       Worktree: $KWT" \
      "Next: finish it by hand (the operator's act: file it through ./scripts/ask.sh and carry on), then re-run this command: resolve the conflicts, git -C '$KWT' add -- progress/, git -C '$KWT' rebase --continue, then git -C '$KWT' push $KWT_REMOTE HEAD:$DEFAULT_BRANCH. Or give it up with git -C '$KWT' rebase --abort. The op changed nothing; it left the rebase as it found it."
  fi
  KWT_REBASE_OURS=true
  # Dirty guard FIRST: it is local, so it must run even when the fetch below fails.
  if [ "$KWT_DISCARD_DIRTY" != "true" ]; then
    local dirty untracked
    dirty="$(git -C "$KWT" -c core.quotePath=off status --porcelain --untracked-files=no 2>/dev/null || true)"
    if [ -n "$dirty" ]; then
      detail="$(
        echo "       Syncing would 'git reset --hard $KWT_REMOTE/$DEFAULT_BRANCH' and DESTROY them."
        echo "       Worktree: $KWT"
        echo ""
        echo "  Uncommitted changes:"
        echo "$dirty" | sed 's/^/    /'
        # Untracked files are listed as CONTEXT, not refused on: the refusal is scoped to what
        # `reset --hard` destroys, but untracked files accumulate and the remedy below would
        # commit them.
        untracked="$(git -C "$KWT" -c core.quotePath=off ls-files --others --exclude-standard 2>/dev/null || true)"
        if [ -n "$untracked" ]; then
          echo ""
          echo "  ALSO PRESENT, untracked — NOT what the refusal above is about, and NOT destroyed by a"
          echo "  reset: these survive every board move and accumulate. A blanket 'add -A' would commit"
          echo "  them to the trunk:"
          echo "$untracked" | sed 's/^/    /'
        fi
      )"
      # THE FLAG IS THE FIRST ROUTE for an op's own leftover: one the unattended profile allows, where the hand routes below are the
      # operator's act. Named for this command when it takes the flag (KWT_TAKES_DISCARD), otherwise the commands that do are named.
      local flag_route
      if [ "$KWT_TAKES_DISCARD" = "true" ]; then
        flag_route="re-run this same command with --discard-dirty: it resets over them and goes on."
      else
        flag_route="this command does not take --discard-dirty; move-issue.sh, finish-pr.sh, register-commit.sh, subtask.sh and archive.sh --apply do: re-run the op that failed with --discard-dirty, then this command."
      fi
      # kit-route: git -C '$KWT' => the operator's act, named so in this Next:
      kit_refuse 1 kanban-sync-dirty \
        "Error: the kanban worktree has uncommitted tracked changes — refusing to sync." \
        "$detail" \
        "Next: read the changes above first. A board op leaves uncommitted changes here only when it failed mid-write, so changes you did not see an op fail on are not an op's: ask (./scripts/ask.sh --role <role> \"<question>\" --default \"leave them and stop\")." \
        "      If you saw an op of yours fail mid-write, these are its changes, and no other lane runs (--discard-dirty is single-operator only: with a second lane running it can destroy work you never saw): ${flag_route}" \
        "      Or resolve them by hand, one of two ways (the operator's act: file it through ./scripts/ask.sh and carry on), then re-run. Keep them — commit AND push (an unpushed commit BLOCKS the next sync until it lands), which publishes them to $KWT_REMOTE/$DEFAULT_BRANCH for everyone, unchecked:" \
        "        git -C '$KWT' add -- progress/ && git -C '$KWT' commit -m '…' && git -C '$KWT' push $KWT_REMOTE HEAD:$DEFAULT_BRANCH" \
        "        (SCOPED TO progress/ ON PURPOSE — 'add -A' in this worktree commits everything in" \
        "         it straight to $DEFAULT_BRANCH, with no branch and no gate in between.)" \
        "      A path listed above that is NOT under progress/ was left staged by a landing cut short (code) or by a register-commit.sh cut short (a register, PROJECT.md or other metadata): that commit would not take it, and the next op would refuse again. Once you see it is only that op's, whose branch or own checkout still holds the work, set it aside and run that op again:  git -C '$KWT' reset --hard HEAD" \
        "      Or set them aside, recoverable with  git -C '$KWT' stash pop:  git -C '$KWT' stash push"
    fi
  fi

  # Checked again at sync time; the tree is known clean (or opted out) by here.
  kwt__ensure_detached || return 1   # return-class: relay

  if ! git -C "$KWT" fetch "$KWT_REMOTE" "$DEFAULT_BRANCH" --quiet 2>/dev/null; then
    # OFFLINE: proceed (a board move is a local file move) but say what state this acts on and
    # what happens next. KWT_SYNCED is the seam; the return stays 0 so a `set -e` caller goes
    # on. The commit this op makes is recorded, and the next sync that reaches the remote publishes it, or refuses over it (kwt_sync).
    KWT_SYNCED=false
    # The dirty guard above was skipped by --discard-dirty and the reset that would discard is the online path's: do it here, or the op's commit takes the leftover with it and records it as its own.
    if [ "$KWT_DISCARD_DIRTY" = "true" ]; then
      git -C "$KWT" reset -q --hard HEAD >/dev/null 2>&1 || true
    fi
    {
      echo "Warning: could not fetch $KWT_REMOTE/$DEFAULT_BRANCH (offline?) — proceeding on LOCAL state."
      echo "         This op is about to act on the board as of the last successful sync, not as of"
      echo "         the trunk: a card another session has already moved may be moved again here."
      echo "         Its push will also fail while the remote is unreachable. The commit is recorded: the next"
      echo "         sync that reaches the remote publishes it as it was made, and REFUSES rather than resets over it if that push is refused or conflicts — to push it yourself when the remote"
      # kit-route: git -C '$KWT' push => the operator's act, named so on this line
      echo "         returns (the operator's act: file it through ./scripts/ask.sh and carry on):  git -C '$KWT' push $KWT_REMOTE HEAD:$DEFAULT_BRANCH"
    } >&2
    KWT_CLEAN_AT_SYNC=true
    return 0
  fi
  KWT_SYNCED=true

  # ── UNPUSHED-COMMIT GUARD, between the fetch and the reset. The dirty guard cannot see a
  #    commit (the tree is clean after one), and reset --hard would orphan it silently.
  #    kwt_finalize's message and check-board.sh's [f] arm only inform an operator between
  #    ops, and an unattended run never pauses there.
  #    NO OPT-OUT FLAG: discarding a commit should cost a deliberate hand command.
  local unpushed
  unpushed="$(git -C "$KWT" log --format='%h %an %s' "$KWT_REMOTE/$DEFAULT_BRANCH..HEAD" 2>/dev/null || true)"
  # Commits an earlier op of this tool recorded and could not publish are published here, all of them or none; what it cannot publish is refused below.
  # A caller that changes nothing (KWT_NO_PUBLISH=true, finish-pr.sh --dry-run) publishes and resets nothing. It is told what a real sync would
  # do, read with the real sync's own read-only checks: the commits (KWT_WOULD_PUBLISH) and, for each landing among them, "published" (the trunk
  # has not moved: its fast-forward) or "dropped" (it has, and the branch holds the work) in KWT_WOULD_LANDINGS ("<squash>\t<issue>\t<branch>\t<what>"
  # a line), and the sync stops there, the worktree as it found it. A landing the branch no longer holds, on a moved trunk, is refused below
  # exactly as a real sync refuses it (kanban-sync-landing-stale), and so is any commit no record names.
  KWT_WOULD_PUBLISH=""; KWT_WOULD_LANDINGS=""
  if [ -n "$unpushed" ] && [ "$KWT_NO_PUBLISH" = true ] && kwt__all_recorded; then
    local wl wsha wiss wbr wrd what=published
    wl="$(kwt__landings_past)"
    git -C "$KWT" merge-base --is-ancestor "$KWT_REMOTE/$DEFAULT_BRANCH" HEAD 2>/dev/null || what=dropped
    KWT_STALE_LANDING=""
    if [ -n "$wl" ] && [ "$what" = dropped ]; then
      while IFS=$'\t' read -r wsha wiss wbr wrd; do
        [ -n "$wsha" ] || continue
        kwt__landing_held "$wrd" "$wbr" && continue
        KWT_STALE_LANDING="$(printf '%s\t%s\t%s\t%s' "$wsha" "$wiss" "$wbr" "$wrd")"; break
      done <<< "$wl"
    fi
    if [ -z "$KWT_STALE_LANDING" ]; then
      KWT_WOULD_PUBLISH="$(git -C "$KWT" log --reverse --format='         %h %s' "$KWT_REMOTE/$DEFAULT_BRANCH..HEAD" 2>/dev/null || true)"
      while IFS=$'\t' read -r wsha wiss wbr wrd; do
        [ -n "$wsha" ] || continue
        KWT_WOULD_LANDINGS="$KWT_WOULD_LANDINGS$(printf '%s\t%s\t%s\t%s' "$wsha" "$wiss" "$wbr" "$what")"$'\n'
      done <<< "$wl"
      return 0
    fi
  fi
  if [ -n "$unpushed" ] && [ "$KWT_NO_PUBLISH" != true ] && kwt__publish_recorded; then
    unpushed="$(git -C "$KWT" log --format='%h %an %s' "$KWT_REMOTE/$DEFAULT_BRANCH..HEAD" 2>/dev/null || true)"
  fi
  [ -n "$unpushed" ] || kwt__pending_prune
  if [ -n "$unpushed" ] && [ -n "${KWT_STALE_LANDING:-}" ]; then
    # A landing's squash the trunk moved under, whose branch no longer holds what the landing read: the squash is the only copy of that
    # work, so the sync drops nothing, and the drop is the operator's, after the work is kept.
    local sl_sha sl_iss sl_br sl_rd
    IFS=$'\t' read -r sl_sha sl_iss sl_br sl_rd <<< "$KWT_STALE_LANDING"
    # kit-route: git -C '$MAIN_ROOT' branch => the operator's act, named so in this Next:
    # kit-route: git -C '$KWT' rebase --onto => the operator's act, named so in this Next:
    kit_refuse 1 kanban-sync-landing-stale \
      "Error: the kanban worktree holds the squash ${sl_sha:0:9} of a landing that was never published (${sl_iss}, '${sl_br}', read at ${sl_rd:0:9}), and $KWT_REMOTE/$DEFAULT_BRANCH has moved since, so it is not the tree its gate read — refusing to publish it." \
      "       It would be dropped and the landing re-run, but '${sl_br}' no longer holds the commit the landing read (deleted or moved by hand, here and as last fetched), so the squash is the only copy of that work. Nothing was published or dropped." \
      "Next: keep the work as a branch (the operator's act), then drop the squash (the operator's act too: file both through ./scripts/ask.sh and carry on; the drop keeps every commit made on top of it, which the next sync then refuses over until it is published), then send ${sl_iss} back to Dev to land it again from what was kept:" \
      "         git -C '$MAIN_ROOT' branch '${sl_br}-unlanded' ${sl_sha}" \
      "         git -C '$KWT' rebase --onto ${sl_sha}^ ${sl_sha}" \
      "         ./scripts/move-issue.sh ${sl_iss} in_progress --role QA --note \"<why: its landing was never published and its branch no longer holds the work>\""
  fi
  if [ -n "$unpushed" ]; then
    detail="$(
      echo "       Syncing would 'git reset --hard $KWT_REMOTE/$DEFAULT_BRANCH' and make them UNREACHABLE"
      echo "       from any ref — recoverable only from 'git reflog --all', and invisible to"
      echo "       check-board.sh once that has happened."
      echo "       Worktree: $KWT"
      echo ""
      echo "  Unpushed (commit, author, subject):"
      echo "$unpushed" | sed 's/^/    /'
    )"
    local replay replay_text=""
    if replay="$(kwt__replay_lines)" && [ -n "$replay" ]; then
      replay_text="      If you did not see the op fail, you need no record of it when every commit above is a board move: each is one card's rename (or one note) plus the one Activity line the mover appends, read from what the commit changed and not from its subject. The operator may discard them and replay them through the mover, oldest first, so every check runs and nothing unchecked reaches the trunk:
        git -C '$KWT' reset --hard $KWT_REMOTE/$DEFAULT_BRANCH
$(printf '%s\n' "$replay" | sed 's/^/        /')
      A replayed move the mover refuses is refused on its own terms: read its Next:."
    fi
    # A LANDING AMONG THEM IS NEVER REBASED: the fetch-and-rebase below would publish a squash no gate read. The landing's own
    # route: while the trunk has not moved and every commit is recorded, the plain push (a commit no record names is never published
    # by it: then only the ask); once the trunk has moved, drop each squash (newest first, so an older one's sha stands) keeping what
    # is on top of it, then re-run each landing.
    local lp lcmd="" lrun="" lsha liss lbr lrd lwhy lask=""
    lp="$(kwt__landings_past)"
    if [ -n "$lp" ]; then
      kwt__all_recorded || lask="      A commit no record names, made by hand or another author's, is among them: publish none and discard none of them; ask (./scripts/ask.sh --role <role> \"<question>\" --default \"leave them and stop\")."
      if git -C "$KWT" merge-base --is-ancestor "$KWT_REMOTE/$DEFAULT_BRANCH" HEAD 2>/dev/null; then
        if [ -z "$lask" ]; then
          lwhy="$KWT_REMOTE/$DEFAULT_BRANCH has not moved and every commit is one a record names, so the plain push publishes them as made, the squash as its gate read it, with no fetch and no rebase. If that push is refused and $KWT_REMOTE/$DEFAULT_BRANCH has moved, run this op again: its sync drops the squash and names the re-run; if it is refused for another reason, git's words say why: ask (./scripts/ask.sh). The command is the operator's act: file it through ./scripts/ask.sh and carry on:"
          # kit-route: git -C '$KWT' push => the operator's act, named so on this line
          lcmd="        git -C '$KWT' push $KWT_REMOTE HEAD:$DEFAULT_BRANCH"   # the operator's act: lwhy, printed above it, says so
        else
          lwhy="$KWT_REMOTE/$DEFAULT_BRANCH has not moved, but a push would publish a commit no record names along with the squash, so none is offered:"
        fi
      else
        lwhy="$KWT_REMOTE/$DEFAULT_BRANCH has moved since, so a squash is not the tree its gate read: drop each, newest first, keeping every commit on top of it, then re-run each landing, which gates it on the trunk as it is now (the commits kept are then published, or refused over, by the next op). Each drop is the operator's act: file it through ./scripts/ask.sh and carry on:"
        while IFS=$'\t' read -r lsha liss lbr lrd; do
          [ -n "$lsha" ] || continue
          # kit-route: git -C '$KWT' rebase --onto => the operator's act, named so on this line
          lcmd="        git -C '$KWT' rebase --onto ${lsha}^ ${lsha}"$'\n'"$lcmd"   # the operator's act: lwhy, printed above it, says so
          lrun="$lrun"$'\n'"        ./scripts/finish-pr.sh ${liss}"
        done <<< "$lp"
        lcmd="${lcmd%$'\n'}"
        lrun="      Then re-run each landing:$lrun"
      fi
      kit_refuse 1 kanban-sync-unpushed \
        "Error: the kanban worktree holds commit(s) that are NOT on $KWT_REMOTE/$DEFAULT_BRANCH, among them a landing's squash ($(printf '%s\n' "$lp" | cut -f2 | tr '\n' ' ' | sed 's/ $//')) — refusing to sync." \
        "$detail" \
        "Next: a landing's squash is published only as the tree its gate read, never rebased, so the fetch-and-rebase route an ordinary commit takes is not offered. $lwhy" \
        ${lcmd:+"$lcmd"} \
        ${lrun:+"$lrun"} \
        ${lask:+"$lask"}
    fi
    # kit-route: git -C '$KWT' => the operator's act, named so in this Next:
    kit_refuse 1 kanban-sync-unpushed \
      "Error: the kanban worktree holds commit(s) that are NOT on $KWT_REMOTE/$DEFAULT_BRANCH — refusing to sync." \
      "$detail" \
      "Next: a push from a killed op may still be in flight (a lock reaped as abandoned just before this refusal is the sign): re-run once first. If this refusal comes back, read each commit above. The push below publishes ALL of them to $KWT_REMOTE/$DEFAULT_BRANCH for everyone, as they were made, with none of the checks the tool that makes such a commit runs. Publishing, discarding and replaying them are the operator's act: file it through ./scripts/ask.sh and carry on." \
      ${replay_text:+"$replay_text"} \
      "      The operator's criterion for publishing: an op of yours failed and named every one of these commits in its \"Commits that did NOT land\" list (or in the exit text of an op that ended after its commit while its push was still to run or in flight); name that op in the ask. The author column cannot tell you an op made a commit: a commit made by hand carries the same author, and can carry a move's subject. The operator's commands:" \
      "        git -C '$KWT' fetch $KWT_REMOTE $DEFAULT_BRANCH && git -C '$KWT' rebase $KWT_REMOTE/$DEFAULT_BRANCH" \
      "        git -C '$KWT' push $KWT_REMOTE HEAD:$DEFAULT_BRANCH" \
      "      Or, if EVERY commit above is one op's own and you still have that op's command (the exit text or the failed op's output named it), the operator's act is to discard them, and yours then to run that command again; the board is then as the trunk has it, and nothing else is lost:" \
      "        git -C '$KWT' reset --hard $KWT_REMOTE/$DEFAULT_BRANCH" \
      "      A commit that  git log $KWT_REMOTE/$DEFAULT_BRANCH..$DEFAULT_BRANCH  run in your main checkout also lists is local work of the main checkout, which this worktree was built from. It is not this tool's to publish, and never through this worktree: publishing it is the operator's act, done from the main checkout by the person who made it when it is ready. If you did not make it, ask (./scripts/ask.sh --role <role> \"<question>\" --default \"leave them and stop\")." \
      "      Any other commit — made by hand, or another author's — publish none of them and discard none of them: ask (./scripts/ask.sh --role <role> \"<question>\" --default \"leave them and stop\")."
  fi

  git -C "$KWT" reset --hard "$KWT_REMOTE/$DEFAULT_BRANCH" --quiet
  KWT_CLEAN_AT_SYNC=true
  return 0
}

# kwt_commit <message> <what> [<next>] — commit what the caller staged in $KWT. A refusal (the commit-msg hook, a
# pre-commit gate) resets the WHOLE board worktree to its HEAD (`reset --hard`; untracked files stay) and ends the
# op, so the half-done change is not left staged for the next op to refuse over. That is safe because the sync
# refused tracked changes at the start and the lock excludes other ops; a hand edit made in the worktree during
# the op is lost. <what> is the noun the Error line names ("the move"); <next> (text only, no "Next:") replaces the default.
kwt_commit() {
  local msg="$1" what="${2:-this change}" nxt="${3:-}"
  KWT_COMMITTING_FROM="$(git -C "$KWT" rev-parse HEAD 2>/dev/null || true)"
  if git -C "$KWT" commit -m "$msg" --quiet; then
    KWT_UNPUSHED="$(git -C "$KWT" rev-parse HEAD 2>/dev/null || true)"
    [ -z "$KWT_UNPUSHED" ] || kwt__pending_record "$KWT_UNPUSHED" "$KWT_COMMITTING_FROM"
    KWT_COMMITTING_FROM=""
    return 0
  fi
  KWT_COMMITTING_FROM=""
  if git -C "$KWT" reset -q --hard HEAD >/dev/null 2>&1; then
    kit_refuse 1 kanban-commit-refused \
      "Error: the commit in the kanban worktree was refused (the reason is printed above), so ${what} was not made." \
      "       The kanban worktree was put back as the sync left it (a hand edit made in it during this run is dropped with the staged change); nothing was changed on the trunk." \
      "Next: ${nxt:-remove what the refusal named (a tool trailer, a bad role prefix, a note the commit-msg hook rejects), then run the same command again.}"
  fi
  # kit-route: git -C '$KWT' => the operator's act, named so in this Next:
  kit_refuse 1 kanban-commit-refused \
    "Error: the commit in the kanban worktree was refused (the reason is printed above), so ${what} was not made." \
    "       The kanban worktree could NOT be put back: it may still hold the staged change (a landing ended by a signal resets it on exit), and every board op refuses while it does." \
    "Next: putting the board worktree back is the operator's act: file it through ./scripts/ask.sh and carry on. Once it is back, fix what the refusal named and run the same command again:" \
    "         git -C '$KWT' reset --hard HEAD"
}

# kwt__sq <string> — the string as one single-quoted shell word (an embedded ' becomes '\''), for a command a Note prints.
kwt__sq() { printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\\\\''/g")"; }

# kwt__landed_paths <commit> — the paths <commit> added or changed, NUL-separated.
kwt__landed_paths() { git -C "$KWT" diff-tree --no-commit-id --name-only -r --diff-filter=AM -z "$1" 2>/dev/null; }

# kwt__same_as_landed <checkout root> <landed commit> <path> — the checkout's copy is exactly what landed: its raw bytes are what checking <landed commit> out
# writes, and its index entry is the landed blob, its HEAD's or one the trunk held at that path, so clearing it loses nothing and a "differs" warning would be false (it may differ from HEAD).
kwt__same_as_landed() {
  local want idx
  [ -n "$2" ] && [ -f "$1/$3" ] && [ ! -L "$1/$3" ] || return 1   # return-class: predicate
  want="$(git -C "$KWT" rev-parse --verify --quiet "$2:$3" 2>/dev/null)" || return 1   # return-class: predicate
  git -C "$KWT" cat-file --filters "$2:$3" 2>/dev/null | cmp -s - "$1/$3" || return 1   # return-class: predicate
  idx="$(GIT_LITERAL_PATHSPECS=1 git -C "$1" ls-files --stage -- "$3" 2>/dev/null | awk 'NR==1 {print $2}')"
  [ -z "$idx" ] || [ "$idx" = "$want" ] || [ "$idx" = "$(git -C "$1" rev-parse --verify --quiet "HEAD:$3" 2>/dev/null)" ] || kwt__path_held_blob "$2" "$3" "$idx"
}

# kwt__clear_landed_copies <commit> — in the main checkout, put back to HEAD (or remove, where HEAD lacks the path) each copy, untracked, staged or
# edited, of a path <commit> added or changed whose bytes are exactly what checking <commit> out would write: the fast-forward writes those same bytes, so
# nothing is lost. All or nothing, and only when the fast-forward will follow: the checkout holds nothing the trunk lacks (HEAD is an ancestor of <commit>),
# every copy is such an exact one, and nothing else tracked is dirty. Otherwise nothing is cleared. Prints one line when it cleared any.
# THERE IS A WINDOW: each copy is compared and later written with no second comparison between, so a copy edited in between is put back
# to HEAD with its edit. It is a few git calls long, and the whole clear is skipped unless the fast-forward follows.
kwt__clear_landed_copies() {
  local c="$1" rel want idx head n=0 plan="" d
  [ -n "$c" ] || return 0
  git -C "$MAIN_ROOT" merge-base --is-ancestor HEAD "$c" 2>/dev/null || return 0
  while IFS= read -r -d '' rel; do
    case "$rel" in *$'\n'*) return 0 ;; esac   # the plan below is one path a line
    [ -e "$MAIN_ROOT/$rel" ] || [ -L "$MAIN_ROOT/$rel" ] || continue
    [ -n "$(GIT_LITERAL_PATHSPECS=1 git -C "$MAIN_ROOT" status --porcelain -- "$rel" 2>/dev/null)" ] || continue   # no copy: the path is as HEAD has it
    [ -f "$MAIN_ROOT/$rel" ] && [ ! -L "$MAIN_ROOT/$rel" ] || return 0
    want="$(git -C "$KWT" rev-parse --verify --quiet "$c:$rel" 2>/dev/null || true)"
    [ -n "$want" ] || return 0
    # the raw bytes against what a checkout would write: a hash of the copy goes through the clean filter, which can drop what the copy holds
    git -C "$MAIN_ROOT" cat-file --filters "$c:$rel" 2>/dev/null | cmp -s - "$MAIN_ROOT/$rel" || return 0
    idx="$(GIT_LITERAL_PATHSPECS=1 git -C "$MAIN_ROOT" ls-files --stage -- "$rel" 2>/dev/null | awk 'NR==1 {print $2}' || true)"
    head="$(git -C "$MAIN_ROOT" rev-parse --verify --quiet "HEAD:$rel" 2>/dev/null || true)"
    if [ -n "$idx" ] && [ "$idx" != "$want" ] && [ "$idx" != "$head" ]; then return 0; fi
    plan="$plan$rel"$'\n'
  done < <(kwt__landed_paths "$c")
  [ -n "$plan" ] || return 0
  while IFS= read -r -d '' d; do
    case $'\n'"$plan" in *$'\n'"$d"$'\n'*) : ;; *) return 0 ;; esac
  done < <({ git -C "$MAIN_ROOT" diff --name-only --no-renames -z; git -C "$MAIN_ROOT" diff --cached --name-only --no-renames -z; } 2>/dev/null)
  while IFS= read -r rel; do
    [ -n "$rel" ] || continue
    head="$(git -C "$MAIN_ROOT" rev-parse --verify --quiet "HEAD:$rel" 2>/dev/null || true)"
    if [ -n "$head" ]; then
      GIT_LITERAL_PATHSPECS=1 git -C "$MAIN_ROOT" checkout -q HEAD -- "$rel" >/dev/null 2>&1 || continue
    else
      GIT_LITERAL_PATHSPECS=1 git -C "$MAIN_ROOT" rm -q --cached -f -- "$rel" >/dev/null 2>&1 || true
      rm -f -- "$MAIN_ROOT/$rel" || continue
    fi
    n=$((n + 1))
  done <<KWT_CLEAR_EOF
$plan
KWT_CLEAR_EOF
  [ "$n" -eq 0 ] || echo "Cleared $n copy(ies) in the main checkout that held exactly what was landed."
  return 0
}

# kwt__path_held_blob <commit> <path> <blob> — status 0 when a commit in <commit>'s history left <path> holding <blob>: a staged entry of that blob is
# the trunk's own, and dropping it loses nothing.
kwt__path_held_blob() {
  local s
  while IFS= read -r s; do
    [ -n "$s" ] || continue
    [ "$(git -C "$KWT" rev-parse --verify --quiet "$s:$2" 2>/dev/null || true)" != "$3" ] || return 0
  done <<KWT_HELD_EOF
$(GIT_LITERAL_PATHSPECS=1 git -C "$KWT" log --format=%H "$1" -- "$2" 2>/dev/null)
KWT_HELD_EOF
  return 1   # return-class: predicate
}

# kwt__clear_absent_copies <checkout root> <landed commit> — in that checkout, remove each copy of a path <landed commit> added or changed that the checkout's
# HEAD LACKS, when the copy is the blob <landed commit> holds there: its object id (hash-object, what `git add` would store) is that blob's, its raw bytes
# are what checking the commit out writes, and the index holds no entry for the path, an entry of that same blob, or an entry of a blob the trunk held at that
# path before (the trunk's copy, staged by the stale-copy refusal's own route, `git checkout <remote>/<trunk> -- <path>`, before the edit was made on it). The blob is read from the commit this
# landing pushed, never from the trunk as it stands later. Nothing is lost: the trunk holds it. WHY: in a checkout whose HEAD lacks the path,
# `git checkout <remote>/<trunk> -- <path>` STAGES it, and a staged add outlives the trunk moving the path: the checkout then sits behind the trunk
# with the card staged, every later landing leaves it untouched, and the one allowed command that unstages it, `git checkout --no-overlay HEAD -- <path>`,
# deletes the file too, so it is no agent's route. Path by path, whether or not a fast-forward follows. Left as they are: a path HEAD has, a path git
# reports no copy of (a path under a symlinked directory among them: git does not read past the link, so nothing outside the checkout is touched),
# a copy that differs, a staged entry of a blob the trunk never held there, a symlink, a path holding a newline. One line per path it removes, naming it. A staged entry of exactly
# that blob whose file is already gone (`AD`) is cleared too, with a line. When the file cannot be removed the entry just dropped goes back and a line says so: the
# copy is never left half cleared.
# THERE IS A WINDOW, as in kwt__clear_landed_copies: each copy is compared and later removed with no second comparison between, so a copy edited in
# between is removed with its edit. It is a few git calls long, and what it removes is a copy of a blob the trunk holds.
kwt__clear_absent_copies() {
  local root="$1" c="$2" rel want idx idxmode short restored lost
  [ -n "$root" ] && [ -n "$c" ] || return 0
  short="$(git -C "$KWT" rev-parse --short "$c" 2>/dev/null || echo "$c")"
  while IFS= read -r -d '' rel; do
    case "$rel" in *$'\n'*) continue ;; esac
    [ -n "$(GIT_LITERAL_PATHSPECS=1 git -C "$root" status --porcelain -- "$rel" 2>/dev/null)" ] || continue   # no copy git can see: nothing of the checkout's to clear
    git -C "$root" rev-parse --verify --quiet "HEAD:$rel" >/dev/null 2>&1 && continue
    want="$(git -C "$KWT" rev-parse --verify --quiet "$c:$rel" 2>/dev/null || true)"
    [ -n "$want" ] || continue
    idx="$(GIT_LITERAL_PATHSPECS=1 git -C "$root" ls-files --stage -- "$rel" 2>/dev/null | awk 'NR==1 {print $2}' || true)"
    idxmode="$(GIT_LITERAL_PATHSPECS=1 git -C "$root" ls-files --stage -- "$rel" 2>/dev/null | awk 'NR==1 {print $1}' || true)"
    if [ ! -e "$root/$rel" ] && [ ! -L "$root/$rel" ]; then
      # A staged entry of exactly the landed blob whose file is gone (`AD`): nothing is left to remove but the entry. A `git pull --ff-only` that does not change the path
      # leaves it behind as a deletion (` D <path>`), and a later pull that does change it is refused for it.
      [ -n "$idx" ] && [ "$idx" = "$want" ] || continue
      GIT_LITERAL_PATHSPECS=1 git -C "$root" rm -q --cached -f -- "$rel" >/dev/null 2>&1 || continue
      echo "Cleared the staged entry of $(kwt__sq "$rel") from this checkout: it was exactly the blob $short landed, its file was already gone, and this checkout's HEAD lacks the path, so the trunk holds it."
      continue
    fi
    [ -f "$root/$rel" ] && [ ! -L "$root/$rel" ] || continue
    [ "$(git -C "$root" hash-object -- "$rel" 2>/dev/null || true)" = "$want" ] || continue
    git -C "$root" cat-file --filters "$c:$rel" 2>/dev/null | cmp -s - "$root/$rel" || continue
    [ -z "$idx" ] || [ "$idx" = "$want" ] || kwt__path_held_blob "$c" "$rel" "$idx" || continue
    if [ -n "$idx" ]; then GIT_LITERAL_PATHSPECS=1 git -C "$root" rm -q --cached -f -- "$rel" >/dev/null 2>&1 || continue; fi
    if ! rm -f -- "$root/$rel" 2>/dev/null; then
      # Never a half-state: the entry just dropped goes back with the mode it had (update-index, not `git add`: add refuses a path the ignore rules name once its entry is gone),
      # so the copy is as it was and the caller's Note describes what is there. "staged as it was" is printed only when that worked.
      restored=""; lost=""
      if [ -n "$idx" ]; then
        if [ -n "$idxmode" ] && GIT_LITERAL_PATHSPECS=1 git -C "$root" update-index --add --cacheinfo "$idxmode,$idx,$rel" >/dev/null 2>&1; then restored=1
        else lost=" Its staged entry was dropped and could not be put back: stage it again with git add -f."; fi
      fi
      echo "Could not remove $(kwt__sq "$rel") from this checkout (rm failed), so it was left${restored:+, staged as it was}: it holds exactly the blob $short landed, and removing it is the operator's act.$lost"
      continue
    fi
    echo "Cleared $(kwt__sq "$rel") from this checkout: it held exactly the blob $short landed, and this checkout's HEAD lacks the path, so the trunk holds it."
  done < <(kwt__landed_paths "$c")
  return 0
}

# ---------------------------------------------------------------------------
# Finalize: push the worktree's HEAD to the trunk, then keep the operator's
# view / local branch ref current:
#   - main checked out on the trunk, clean tree → merge --ff-only (moves ref +
#     index + worktree together; the board view stays live).
#   - main checked out on the trunk, dirty tree → leave untouched (stale-until-pull).
#   - the trunk NOT checked out anywhere       → update-ref the local branch to
#     <remote>/<trunk> so it's current when the operator returns to it.
# NEVER update-ref a branch checked out in another worktree (it desyncs that
# worktree's index — makes the operator's checkout look dirty).
# kwt_finalize [--no-rebase] — the landing's form (finish-pr.sh): a lost race is not rebased (git_push_with_retry --no-rebase), and
# the commit is DROPPED, not left for the next op's sync to publish: HEAD goes back to the commit's parent and the record of the commit
# goes with it. The parent, not <remote>/<trunk>: an earlier op's recorded commit the sync could not publish (it ran offline) is under
# this one, and stays, recorded, for the next sync to publish. Returns 2 then, and prints nothing more; the caller refuses and names the re-run.
# ---------------------------------------------------------------------------
kwt_finalize() {
  # Captured BEFORE the push, only to tell "the retry rebased this op's commit" from "the
  # commit is unreferenced". It is not the operand of the ancestry check below.
  local pre_head norebase="" push_rc=0 under=""
  [ "${1:-}" != "--no-rebase" ] || norebase="--no-rebase"
  pre_head="$(git -C "$KWT" rev-parse HEAD 2>/dev/null || true)"
  # A LANDING UNDER THIS OP'S COMMIT (its sync ran offline and built on a squash an earlier landing could not publish) is not rebased either:
  # the push is --no-rebase, and a refused one leaves every commit where it is, recorded, for the next online sync to publish or drop.
  if [ -z "$norebase" ]; then under="$(kwt__landings_past)"; [ -z "$under" ] || norebase="--no-rebase"; fi

  # Through the shared retry wrapper, never a bare push.
  git_push_with_retry "$KWT" "$KWT_REMOTE" "$DEFAULT_BRANCH" ${norebase:+"$norebase"} || push_rc=$?
  if [ "$push_rc" -eq 2 ] && [ -n "$norebase" ] && [ -z "$under" ]; then
    # Nothing was pushed and HEAD is the commit this op made: drop it and its record, so no later sync publishes a tree no gate read.
    # Back to its parent: a recorded commit under it is an earlier op's, and the prune keeps its line (it is still past <remote>/<trunk>).
    git -C "$KWT" reset -q --hard "${pre_head}^" >/dev/null 2>&1 || true
    kwt__pending_prune
    KWT_UNPUSHED=""; KWT_UNPUSHED_LANDING=false
    return 2   # return-class: relay
  fi
  if [ "$push_rc" -ne 0 ]; then
    # A retry that rebased the commit and was then refused leaves HEAD on a commit no record names, so the next sync would refuse where it publishes this one: put it back (the tree is clean).
    if [ -n "$pre_head" ] && [ "$(git -C "$KWT" rev-parse HEAD 2>/dev/null || true)" != "$pre_head" ]; then
      git -C "$KWT" reset -q --hard "$pre_head" >/dev/null 2>&1 || true
    fi
    KWT_UNPUSHED=""   # this text is the report; the exit must not repeat it
    echo "Error: push of HEAD → $KWT_REMOTE/$DEFAULT_BRANCH failed (git's reason is printed above)." >&2
    echo "       The commit was made LOCALLY in the kanban worktree but is NOT on $KWT_REMOTE." >&2
    if [ "$KWT_UNPUSHED_LANDING" = true ] || [ -n "$under" ]; then
      KWT_UNPUSHED_LANDING=false
      kwt__landing_left_next "$under" >&2   # its own Next: line, the landing's
    else
      echo "       If this op recorded the commit (it does, unless the record could not be written), the next kanban op's sync publishes it as made once $KWT_REMOTE answers," >&2
      echo "       and REFUSES rather than resets over it if that push is refused or conflicts; a commit no record names is only refused over (see kwt_sync), so it is not about to be destroyed." >&2
      echo "Next: publish it yourself, or when the next op refuses over it (the operator's act: file it through ./scripts/ask.sh and carry on; a rebase that conflicts: resolve, git rebase --continue), once $KWT_REMOTE answers:" >&2
      kwt__publish_next >&2
      kwt__discard_next >&2
    fi
    return 1   # return-class: refusal
  fi

  # ── READ THE REF BACK: a push's exit status is not the commit being on the ref (a mirror can
  #    un-apply it). This is also the one guard that catches an ORPHANED SIBLING, a commit
  #    reachable from no ref, which `git status`, `<remote>/<trunk>..HEAD` and check-board.sh
  #    all miss.
  #    THE OPERAND IS THE POST-PUSH HEAD, NOT $pre_head: a won race rebases, which makes a new
  #    commit and orphans $pre_head on the success path.
  local post_head
  post_head="$(git -C "$KWT" rev-parse HEAD 2>/dev/null || true)"
  KWT_UNPUSHED=""; KWT_UNPUSHED_LANDING=false   # pushed: what follows is judged by the ancestry check, which prints its own text
  if [ -n "$post_head" ]; then
    git -C "$KWT" fetch "$KWT_REMOTE" "$DEFAULT_BRANCH" --quiet 2>/dev/null || true
    kwt__pending_prune
    if ! git -C "$KWT" merge-base --is-ancestor "$post_head" "$KWT_REMOTE/$DEFAULT_BRANCH" 2>/dev/null; then
      {
        echo "Error: the push reported success, but $(git -C "$KWT" rev-parse --short "$post_head" 2>/dev/null || echo "$post_head") is NOT an ancestor of $KWT_REMOTE/$DEFAULT_BRANCH."
        echo "       The commit this op made is not on the trunk. It is not lost — it is"
        echo "       UNREFERENCED, which is the state no board check can see."
        # kit-route: git -C '$MAIN_ROOT' cherry-pick => the operator's act, named so in this Next:
        echo "Next: confirm what it carried, then replay it onto the trunk (the operator's act: file it through ./scripts/ask.sh and carry on), before the next kanban op (reflog expiry is the only clock on it):
         git log -1 $post_head
         git -C '$MAIN_ROOT' cherry-pick $post_head"
        echo "       (cherry-pick preserves the original author and [Role]-prefixed subject.)"
        # Only $pre_head tells a rebased commit from a lost one.
        if [ -n "$pre_head" ] && [ "$pre_head" != "$post_head" ]; then
          echo "       Note: a push retry rebased this op's commit, so it began life as"
          echo "       $(git -C "$KWT" rev-parse --short "$pre_head" 2>/dev/null) — that sha is orphaned BY THE REBASE, not the one to replay."
        fi
      } >&2
      return 1   # return-class: refusal
    fi
  fi

  # The landed sha is the one the ancestry check cleared. Empty means NOT PUBLISHED, and
  # callers refuse on it (fails closed).
  KWT_LANDED_SHA="$(git -C "$KWT" rev-parse --short "$post_head" 2>/dev/null || true)"

  local main_head
  main_head="$(git -C "$MAIN_ROOT" symbolic-ref --short HEAD 2>/dev/null || echo "")"

  if [ "$main_head" = "$DEFAULT_BRANCH" ]; then
    # The trunk is checked out in the operator's main worktree.
    kwt__clear_landed_copies "$post_head"
    if git -C "$MAIN_ROOT" diff --quiet 2>/dev/null && git -C "$MAIN_ROOT" diff --cached --quiet 2>/dev/null; then
      # Clean → fast-forward the live board view.
      git -C "$MAIN_ROOT" fetch "$KWT_REMOTE" "$DEFAULT_BRANCH" --quiet 2>/dev/null || true
      local ff_err ff_ahead
      if ff_err="$(git -C "$MAIN_ROOT" merge --ff-only "$KWT_REMOTE/$DEFAULT_BRANCH" --quiet 2>&1)"; then
        echo "Fast-forwarded the main checkout ($DEFAULT_BRANCH) to keep the board view live."
      else
        # Two causes, told apart by what git says: commits here the trunk lacks (diverged), or an
        # untracked file here that the trunk now tracks (a card just landed from this checkout's
        # working tree).
        ff_ahead="$(git -C "$MAIN_ROOT" rev-list --count "$KWT_REMOTE/$DEFAULT_BRANCH..HEAD" 2>/dev/null || echo 0)"
        if [ "$ff_ahead" != 0 ]; then
          echo "Note: main checkout could not be fast-forwarded (diverged: it has $ff_ahead commit(s) the trunk lacks); pull manually." >&2
        elif grep -qi -- 'untracked working tree files' <<< "$ff_err"; then
          local _ff_paths="" _ff_l
          while IFS= read -r _ff_l; do
            _ff_l="${_ff_l#"${_ff_l%%[![:space:]]*}"}"
            [ -n "$_ff_l" ] || continue
            _ff_paths="$_ff_paths $(kit_psq "$_ff_l")"
          done <<KWT_FFERR_EOF
$(printf '%s\n' "$ff_err" | sed -n '/^[[:space:]]/p')
KWT_FFERR_EOF
          echo "Note: main checkout could not be fast-forwarded: an untracked file in it is now tracked on the trunk and was left, because only a copy holding exactly what this landing wrote is cleared. If it holds work the trunk lacks, land it first; then, from the main checkout ($MAIN_ROOT), clear it with  git checkout $KWT_REMOTE/$DEFAULT_BRANCH --$_ff_paths  and run  git pull --ff-only . $KWT_REMOTE/$DEFAULT_BRANCH  (it merges the ref that checkout read and fetches nothing, so the trunk cannot move the path in between and leave the copy staged)." >&2
        else
          echo "Note: main checkout could not be fast-forwarded (not diverged; git said: $(printf '%s' "$ff_err" | head -1)); pull manually." >&2
        fi
      fi
    else
      # A copy of a path the checkout's HEAD has gets the checkout route; one of a path HEAD lacks never does (it would stage it: kwt__clear_absent_copies).
      # Of those, a copy that is exactly what landed is told apart (kwt__same_as_landed), as register-commit.sh's Note does: clearing it loses nothing.
      local _lc_paths="" _lc_same="" _lc_samec="" _lc_new="" _lc_r
      while IFS= read -r -d '' _lc_r; do
        [ -n "$(GIT_LITERAL_PATHSPECS=1 git -C "$MAIN_ROOT" status --porcelain -- "$_lc_r" 2>/dev/null)" ] || continue
        if ! git -C "$MAIN_ROOT" rev-parse --verify --quiet "HEAD:$_lc_r" >/dev/null 2>&1; then _lc_new="$_lc_new $(kwt__sq "$_lc_r")"
        elif kwt__same_as_landed "$MAIN_ROOT" "$post_head" "$_lc_r"; then _lc_same="$_lc_same $(kwt__sq "$_lc_r")"; _lc_samec="$_lc_samec $(kit_psq "$_lc_r")"; else _lc_paths="$_lc_paths $(kit_psq "$_lc_r")"; fi
      done < <(kwt__landed_paths "$post_head")
      # A staged add of a path HEAD lacks that this landing did not write (a copy staged before the trunk moved its path) keeps the index from ever being
      # quiet, so no later landing fast-forwards this checkout: each is named, and unstaging it is the operator's act (no agent route unstages it whole).
      local _lc_stg="" _lc_stgt="" _lc_landed
      _lc_landed="$(kwt__landed_paths "$post_head" | tr '\0' '\n')"
      while IFS= read -r -d '' _lc_r; do
        case "$_lc_r" in *$'\n'*) continue ;; esac
        grep -qxF -- "$_lc_r" <<< "$_lc_landed" && continue
        _lc_stg="$_lc_stg $(kwt__sq "$_lc_r")"
      done < <(git -C "$MAIN_ROOT" diff --cached --no-renames --name-only -z --diff-filter=A 2>/dev/null)
      # kit-route: git rm --cached => the operator's act, named so in this Note:
      [ -z "$_lc_stg" ] || _lc_stgt=" Its index also holds staged adds of${_lc_stg}, paths this landing did not write and its HEAD lacks: while they stay staged no landing fast-forwards it, and unstaging them is the operator's act (git rm --cached <path>): file it through ./scripts/ask.sh and carry on."
      local _lc_newt=""
      [ -z "$_lc_new" ] || _lc_newt=" Its copy of${_lc_new}, a path its HEAD lacks, gets no checkout route (that would stage it): register-commit.sh removes a copy holding exactly what it landed from the checkout it was run in, not from this one, so removing this one's copy, like any other, is the operator's act, and then git pull --ff-only levels the checkout once nothing else there is dirty."
      # Every other tracked path that keeps the checkout from the fast-forward, which the clauses above leave out: a path HEAD has that this op did not
      # write. One the trunk has since moved (a card a board move took to another column) or deleted is named with where it went, since its edit has no
      # home at that path any more; any other is a local change. Each is cleared, once its edit is landed or not wanted, with git checkout HEAD -- <path>.
      local _lc_mh _lc_o _lc_st _lc_n _lc_mv="" _lc_dl="" _lc_ot="" _lc_nmv=0 _lc_ndl=0 _lc_not=0 _lc_mvmap="" _lc_otht=""
      _lc_mh="$(git -C "$MAIN_ROOT" rev-parse --verify -q HEAD 2>/dev/null || true)"
      if [ -n "$_lc_mh" ]; then
        while IFS= read -r -d '' _lc_st; do
          case "$_lc_st" in
            R*) IFS= read -r -d '' _lc_o || break; IFS= read -r -d '' _lc_n || break; _lc_mvmap="$_lc_mvmap$_lc_o"$'\t'"$_lc_n"$'\n' ;;
            *) IFS= read -r -d '' _lc_o || break ;;
          esac
        done < <(git -C "$KWT" diff --name-status -M -z --diff-filter=R "$_lc_mh" "$post_head" 2>/dev/null)
        while IFS= read -r -d '' _lc_r; do
          case "$_lc_r" in *$'\n'*|*$'\t'*) continue ;; esac
          if grep -qxF -- "$_lc_r" <<< "$_lc_landed"; then continue; fi
          git -C "$MAIN_ROOT" rev-parse --verify --quiet "HEAD:$_lc_r" >/dev/null 2>&1 || continue
          case $'\n'"$_lc_mv$_lc_dl$_lc_ot" in *$'\n'"$_lc_r"$'\n'*) continue ;; esac
          if git -C "$KWT" cat-file -e "$post_head:$_lc_r" 2>/dev/null; then
            _lc_ot="$_lc_ot$_lc_r"$'\n'; _lc_not=$((_lc_not + 1))
          elif _lc_n="$(awk -F'\t' -v o="$_lc_r" '$1 == o { print $2; exit }' <<< "$_lc_mvmap")" && [ -n "$_lc_n" ]; then
            _lc_mv="$_lc_mv$_lc_r"$'\n'; _lc_nmv=$((_lc_nmv + 1))
          else
            _lc_dl="$_lc_dl$_lc_r"$'\n'; _lc_ndl=$((_lc_ndl + 1))
          fi
        done < <({ git -C "$MAIN_ROOT" diff --name-only --no-renames -z; git -C "$MAIN_ROOT" diff --cached --name-only --no-renames -z; } 2>/dev/null)
      fi
      local _lc_q _lc_l
      if [ "$_lc_nmv" -gt 0 ]; then
        _lc_l=""; _lc_q=""
        while IFS= read -r _lc_o; do
          [ -n "$_lc_o" ] || continue
          _lc_n="$(awk -F'\t' -v o="$_lc_o" '$1 == o { print $2; exit }' <<< "$_lc_mvmap")"
          _lc_l="$_lc_l $(kwt__sq "$_lc_o") (now $(kwt__sq "$_lc_n"); the trunk's copy:  git show $(kwt__sq "$KWT_REMOTE/$DEFAULT_BRANCH:$_lc_n") )"; _lc_q="$_lc_q $(kit_psq "$_lc_o")"
        done <<< "$_lc_mv"
        _lc_otht="$_lc_otht Its edit of$_lc_l is at a path the trunk has since moved: re-apply it to the trunk's copy at the new path and land it (./scripts/register-commit.sh), then clear the old one with  git checkout HEAD --$_lc_q  ."
      fi
      if [ "$_lc_ndl" -gt 0 ]; then
        _lc_l=""; _lc_q=""; while IFS= read -r _lc_o; do if [ -n "$_lc_o" ]; then _lc_l="$_lc_l $(kwt__sq "$_lc_o")"; _lc_q="$_lc_q $(kit_psq "$_lc_o")"; fi; done <<< "$_lc_dl"
        _lc_otht="$_lc_otht Its edit of$_lc_l is at a path the trunk has since deleted: keep what you need of it elsewhere, then clear it with  git checkout HEAD --$_lc_q  ."
      fi
      if [ "$_lc_not" -gt 0 ]; then
        _lc_l=""; _lc_q=""; while IFS= read -r _lc_o; do if [ -n "$_lc_o" ]; then _lc_l="$_lc_l $(kwt__sq "$_lc_o")"; _lc_q="$_lc_q $(kit_psq "$_lc_o")"; fi; done <<< "$_lc_ot"
        _lc_otht="$_lc_otht Its local change to$_lc_l stops every fast-forward, and is nowhere else: land it (./scripts/register-commit.sh). Only if nobody needs it, throw it away with  git checkout HEAD --$_lc_q  ."
      fi
      # A landed path's copy is cleared from HEAD too, never with <remote>/<trunk>: that stages a snapshot, and the pull is refused once the trunk changes the path again.
      [ -z "$_lc_otht$_lc_paths$_lc_same" ] || _lc_otht="$_lc_otht Then, from the main checkout ($MAIN_ROOT),  git pull --ff-only  levels it."
      echo "Note: main checkout is on $DEFAULT_BRANCH with local changes — left untouched.${_lc_paths:+ Its copy of a path just landed that differs from what landed holds work the trunk lacks: land it first, then, from the main checkout ($MAIN_ROOT), clear it with  git checkout HEAD --$_lc_paths  (a pull is refused for it otherwise).}${_lc_same:+ Its copy of$_lc_same is exactly what was landed, so clearing it loses nothing: from the main checkout ($MAIN_ROOT),  git checkout HEAD --$_lc_samec  .}${_lc_newt}${_lc_stgt}${_lc_otht}"
    fi
    # The looks-pushed check: this op pushed only the kanban worktree's commit, and a
    # hand-made trunk commit in the main checkout may still be local.
    git_report_ahead_behind "$MAIN_ROOT" "$KWT_REMOTE" "$DEFAULT_BRANCH"
  else
    # The trunk may be checked out in a THIRD worktree, where update-ref would desync its
    # index, so scan all worktrees first.
    git -C "$MAIN_ROOT" fetch "$KWT_REMOTE" "$DEFAULT_BRANCH" --quiet 2>/dev/null || true
    if git -C "$MAIN_ROOT" worktree list --porcelain 2>/dev/null \
         | grep -xF "branch refs/heads/$DEFAULT_BRANCH" >/dev/null; then
      echo "Note: $DEFAULT_BRANCH is checked out in another worktree — its local ref left as-is (pull there when ready; if that folder is gone,  git worktree remove <its path>  frees the branch)." >&2
    else
      # Moved only when the local trunk holds nothing the remote lacks (it is an ancestor of <remote>/<trunk>), with its
      # old value named so a commit made meanwhile is not overwritten. A local trunk holding commits the remote lacks is
      # left where it is, and says so: the landers refuse before this point, and this ref rewrite does not rest on that.
      local _kwt_old _kwt_new="refs/remotes/$KWT_REMOTE/$DEFAULT_BRANCH"
      _kwt_old="$(git -C "$MAIN_ROOT" rev-parse --verify --quiet "refs/heads/$DEFAULT_BRANCH" 2>/dev/null || true)"   # card-read-exempt: the trunk's own ref, not a card's branch
      if [ -z "$_kwt_old" ] || git -C "$MAIN_ROOT" merge-base --is-ancestor "$_kwt_old" "$_kwt_new" 2>/dev/null; then
        git -C "$MAIN_ROOT" update-ref "refs/heads/$DEFAULT_BRANCH" "$_kwt_new" "$_kwt_old" 2>/dev/null || true
      else
        # kit-route: git push $KWT_REMOTE $DEFAULT_BRANCH => the operator's act, named so in this Note:
        echo "Note: local $DEFAULT_BRANCH holds commit(s) $KWT_REMOTE/$DEFAULT_BRANCH lacks, so its ref was not moved to $KWT_REMOTE/$DEFAULT_BRANCH; pushing them is the operator's act: file it through ./scripts/ask.sh and carry on: git push $KWT_REMOTE $DEFAULT_BRANCH" >&2
      fi
    fi
  fi
  return 0
}

# kwt_open_subtasks <parent-id> — print, one per line and relative to $KWT, every card under
# progress/subtasks/<parent-id>/<status>/ whose status is neither qa_complete nor declined. Empty output: no tree,
# or every slice reviewed or declined. A parent reaches qa_complete (or done) only when this prints nothing.
# Read after kwt_sync, so it answers for the published board.
kwt_open_subtasks() {
  local base="$KWT/progress/subtasks/$1" all f
  [ -d "$base" ] || return 0
  all="$(find "$base" -mindepth 2 -maxdepth 2 -type f -name '*.md' 2>/dev/null | sort)"
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    case "$f" in "$base"/qa_complete/*|"$base"/declined/*) continue ;; esac
    printf '%s\n' "${f#"$KWT"/}"
  done <<KWT_OPEN_EOF
$all
KWT_OPEN_EOF
  return 0
}
