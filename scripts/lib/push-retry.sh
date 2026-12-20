#!/usr/bin/env bash
# KIT-CLASS: KIT — shared push-retry machinery for direct-to-trunk pushes.
# See process/EXTRACTION.md.
#
# git_push_with_retry — fetch + rebase-onto-remote-tip + bounded retry, loud and non-zero on
# failure. A trunk commit that loses a push race to a parallel landing must not die silently
# as an orphaned local commit. The ONE definition: any script that pushes a trunk commit
# sources this rather than re-implementing the loop (kanban-worktree.sh does, for kwt_finalize).
#
# Hard constraints:
#   - NEVER `git pull -q 2>/dev/null`: a diverged pull fails silently. Every fetch, push and
#     rebase below is checked by its own exit code.
#   - A CONFLICTING rebase is aborted, reported and returned non-zero: never resolved, never
#     looped. Silent conflict resolution on the trunk is worse than the race.
#   - Bounded by GIT_PUSH_RETRY_MAX. The final failure NAMES the commits that did not land.
#   - A REFUSAL KNOWN TO BE FINAL IS NOT RETRIED: a hook that declines, a protected branch, a credential, a remote that cannot be
#     reached are refused the same way every time, so the first attempt stops and prints what git said. Every other rejection is
#     retried within the bound, because a lost race is worded differently by each server ("incorrect old value provided",
#     "failed to update ref", "fetch first", "non-fast-forward") and a list of those words would be one more thing to outgrow.
#   - A retry waits a short RANDOM pause first (at most GIT_PUSH_RETRY_SLEEP seconds, default 1), so two landings that lost the
#     same race do not retry in step. No pause follows the last attempt.
#
# Usage:
#   git_push_with_retry <repo_dir> <remote> <branch> [max_retries] [--no-rebase]
# --no-rebase (the landing's, finish-pr.sh through kwt_finalize): a rejection read as a lost race is NOT rebased and retried; it
# returns 2 with HEAD where it was, because the tree a rebase makes is one no gate read. The caller refuses and the run is repeated. A rejection
# is read as a race only when a re-fetch shows <remote>/<branch> moved; one that leaves it under HEAD is a refusal, and returns 1.
# It is an argument, never the environment, so no other caller can inherit it.
# Once HEAD is pushed it also pushes the agent records (lib/agent-record.sh), and a record the
# remote refuses never fails the push.
# <repo_dir> is a working tree (or worktree) with the commit(s) already made on <branch>, which
# names both the local and remote branch. Returns 0 once pushed; 1 (reason and unlanded commits
# on stderr) when the bound is exhausted, the initial fetch fails (offline: retrying wastes the
# bound), or a rebase conflicts; 2 only under --no-rebase, for a lost race.
GIT_PUSH_RETRY_MAX="${GIT_PUSH_RETRY_MAX:-5}"   # the bound; a test sets it to exercise the exhaustion (cases/landing-nits.sh).

# Every trunk push also carries the agent records (refs/kit-agent/*), never fatally.
# shellcheck source=agent-record.sh
. "$(dirname "${BASH_SOURCE[0]}")/agent-record.sh"

# _gpr_pause — a random pause of 0.1 to GIT_PUSH_RETRY_SLEEP seconds (default 1; a value that is not a number is read as 1).
_gpr_pause() {
  local s="${GIT_PUSH_RETRY_SLEEP:-1}" d
  case "$s" in ''|*[!0-9.]*) s=1 ;; esac
  d="$(awk -v s="$s" -v r="$RANDOM" 'BEGIN { printf "%.1f", (r % 1000) / 1000 * s + 0.1 }')"
  echo "         waiting ${d}s before the retry (a random pause, so two landings that lost the same race do not retry in step)." >&2
  sleep "$d"
}

git_push_with_retry() {
  local repo="$1" remote="$2" branch="$3" max="$GIT_PUSH_RETRY_MAX" norebase="" _a
  local attempt=0 pre_head _unlanded
  shift 3
  for _a in "$@"; do
    case "$_a" in --no-rebase) norebase=1 ;; *) max="$_a" ;; esac
  done

  pre_head="$(git -C "$repo" rev-parse HEAD 2>/dev/null)" || {
    echo "Error: git_push_with_retry: '$repo' is not a valid git checkout." >&2
    return 1   # return-class: internal
  }

  # Initial fetch: if the remote is flat-out unreachable, no amount of retrying
  # fixes that — fail fast rather than burning the bound on a dead network.
  if ! git -C "$repo" fetch "$remote" "$branch" --quiet; then
    {
      echo "Error: git_push_with_retry: fetch of $remote/$branch failed — remote unreachable or offline."
      echo "       Commits that did NOT land:"
      if _unlanded="$(git -C "$repo" log --oneline "$remote/$branch..HEAD" 2>/dev/null)"; then
        [ -z "$_unlanded" ] || printf '%s\n' "$_unlanded" | sed 's/^/         /'
      else
        echo "         (cannot list: no $remote/$branch ref)"
      fi
    } >&2
    return 1   # return-class: internal
  fi

  while [ "$attempt" -lt "$max" ]; do
    attempt=$(( attempt + 1 ))

    # THE PUSH'S OWN WORDS ARE KEPT: they are the only place the remote says why it refused.
    local push_err push_rc=0
    push_err="$(git -C "$repo" push "$remote" "HEAD:$branch" --quiet 2>&1)" || push_rc=$?
    if [ "$push_rc" -eq 0 ]; then
      echo "git_push_with_retry: pushed HEAD -> $remote/$branch (attempt $attempt/$max)."
      kit_agent_records_push "$repo" "$remote"
      return 0
    fi

    # Stopped only for a refusal known to be final. Words that say the remote moved ahead win over the final ones (a hook can
    # print them); anything unrecognised is retried within the bound, as it always was.
    case "$push_err" in
      *"non-fast-forward"*|*"fetch first"*|*"stale info"*|*"cannot lock ref"*|*"incorrect old value"*|*"failed to lock"*|*"failed to update ref"*) ;;
      *"hook declined"*|*"protected branch"*|*"rule violations"*|*"ermission denied"*|*"denied to"*|*"Authentication failed"*|*"could not read Username"*|*"could not read Password"*|*"Could not resolve host"*|*"Could not read from remote repository"*|*"Repository not found"*|*"Connection refused"*|*"Connection timed out"*|*"unable to access"*)
        {
          echo "Error: git_push_with_retry: $remote refused the push of HEAD to $branch at attempt $attempt/$max, and not because it moved ahead — stopping: a retry would be refused the same way. git said:"
          printf '%s\n' "$push_err" | sed 's/^/         /'
          echo "       Commits that did NOT land:"
          git -C "$repo" log --oneline "$remote/$branch..HEAD" 2>/dev/null | sed 's/^/         /'
          echo "       Whatever refused it (a hook, a branch protection, a credential, the network) has to be answered first; then the push, which is the operator's act:"
          echo "         git -C '$repo' push $remote HEAD:$branch   # the operator's act: file it through ./scripts/ask.sh and carry on"
        } >&2
        return 1   # return-class: internal
        ;;
      *) ;;
    esac

    if [ -n "$norebase" ]; then
      # A LOST RACE IS ONE THE REMOTE SHOWS: re-fetched, $remote/$branch is no longer under this commit. A rejection that leaves it there (a
      # server hook or a policy whose words the lists above do not name), or a re-fetch that fails, is not a race, and the re-run a race's
      # caller prints would be refused the same way: it stops as a final refusal does, with git's words.
      if ! git -C "$repo" fetch "$remote" "$branch" --quiet 2>/dev/null \
         || git -C "$repo" merge-base --is-ancestor "$remote/$branch" HEAD 2>/dev/null; then
        {
          echo "Error: git_push_with_retry: $remote refused the push of HEAD to $branch, and $remote/$branch has not moved (re-fetched, it is still under this commit, or the re-fetch failed), so this is not a lost race — stopping, NOT rebased (--no-rebase). git said:"
          printf '%s\n' "$push_err" | sed 's/^/         /'
          echo "       Commits that did NOT land:"
          git -C "$repo" log --oneline "$remote/$branch..HEAD" 2>/dev/null | sed 's/^/         /'
          echo "       Whatever refused it (a hook, a branch protection, a credential, the network) has to be answered first; then the push, which is the operator's act:"
          echo "         git -C '$repo' push $remote HEAD:$branch   # the operator's act: file it through ./scripts/ask.sh and carry on"
        } >&2
        return 1   # return-class: internal
      fi
      {
        echo "Error: git_push_with_retry: push to $remote/$branch rejected — not a refusal known to be final, and $remote/$branch, re-fetched, has moved past this commit's base: a lost race."
        echo "       NOT rebased (--no-rebase): the commit stays where it was made, and nothing was pushed. git said:"
        printf '%s\n' "$push_err" | sed 's/^/         /'
      } >&2
      return 2   # return-class: predicate
    fi
    echo "Warning: git_push_with_retry: push to $remote/$branch rejected (attempt $attempt/$max) — not a refusal known to be final, so taken as a lost race; fetching + rebasing onto its tip." >&2
    [ "$attempt" -ge "$max" ] || _gpr_pause

    if ! git -C "$repo" fetch "$remote" "$branch" --quiet; then
      echo "Error: git_push_with_retry: re-fetch of $remote/$branch failed mid-retry." >&2
      return 1   # return-class: internal
    fi

    local rb_err rb_unmerged
    if ! rb_err="$(git -C "$repo" rebase "$remote/$branch" --quiet 2>&1)"; then
      rb_unmerged="$(git -C "$repo" diff --name-only --diff-filter=U 2>/dev/null || true)"
      git -C "$repo" rebase --abort >/dev/null 2>&1 || true
      # Read HEAD here, not $pre_head: after an earlier successful rebase, the abort returns
      # HEAD to where THIS attempt began.
      local at_head; at_head="$(git -C "$repo" rev-parse HEAD 2>/dev/null || echo "$pre_head")"
      if [ -n "$rb_unmerged" ]; then
        {
          echo "Error: git_push_with_retry: rebase onto $remote/$branch CONFLICTED — stopping."
          echo "       This does NOT resolve the conflict and does NOT loop. The rebase was"
          echo "       aborted, so HEAD is back where this attempt started: $at_head."
          echo "       Commits that did NOT land:"
          git -C "$repo" log --oneline "$remote/$branch..$at_head" 2>/dev/null | sed 's/^/         /'
          echo "       Resolving the conflict and the push are the operator's act: file it through ./scripts/ask.sh and carry on:"
          echo "         git -C '$repo' rebase $remote/$branch   # fix conflicts, git rebase --continue"
          echo "         git -C '$repo' push $remote HEAD:$branch   # the operator's act: file it through ./scripts/ask.sh and carry on"
        } >&2
      elif grep -q 'Commit-message guard' <<< "$rb_err"; then
        {
          echo "Error: git_push_with_retry: rebase onto $remote/$branch STOPPED with no conflict — stopping."
          echo "       A hook refused a commit being replayed. The guard said:"
          grep -E 'Commit-message guard|Subject:' <<< "$rb_err" | sed 's/^ */         /'
          echo "       The rebase was aborted, so HEAD is back where this attempt started: $at_head."
          echo "       Commits that did NOT land:"
          git -C "$repo" log --oneline "$remote/$branch..$at_head" 2>/dev/null | sed 's/^/         /'
          echo "       Replay them with the escape (it also waives the guard's trailer rule for them; process/MANUAL.md, § Role-attribution commit prefixes), then push:"
          echo "         MSG_OK=1 git -C '$repo' rebase $remote/$branch"
          echo "         git -C '$repo' push $remote HEAD:$branch   # the operator's act: file it through ./scripts/ask.sh and carry on"
        } >&2
      else
        {
          echo "Error: git_push_with_retry: rebase onto $remote/$branch FAILED with no conflict — stopping."
          echo "       git said:"
          sed 's/^/         /' <<< "$rb_err"
          echo "       The rebase was aborted, so HEAD is back where this attempt started: $at_head."
          echo "       Commits that did NOT land:"
          git -C "$repo" log --oneline "$remote/$branch..$at_head" 2>/dev/null | sed 's/^/         /'
          echo "       Fix what git names, then:"
          echo "         git -C '$repo' rebase $remote/$branch"
          echo "         git -C '$repo' push $remote HEAD:$branch   # the operator's act: file it through ./scripts/ask.sh and carry on"
        } >&2
      fi
      return 1   # return-class: internal
    fi
    # Rebase succeeded (or was a no-op) — loop back and retry the push.
  done

  {
    echo "Error: git_push_with_retry: exhausted $max attempts pushing to $remote/$branch."
    echo "       Commits that did NOT land:"
    git -C "$repo" log --oneline "$remote/$branch..HEAD" 2>/dev/null | sed 's/^/         /'
    echo "       Resolve whatever kept losing the race, then push; the push is the operator's act:"
    echo "         git -C '$repo' push $remote HEAD:$branch   # the operator's act: file it through ./scripts/ask.sh and carry on"
  } >&2
  return 1   # return-class: internal
}

# git__worktree_holding <dir> <branch> — prints the path of the worktree that has <branch> checked out, or nothing.
git__worktree_holding() {
  git -C "$1" worktree list --porcelain 2>/dev/null | awk -v b="refs/heads/$2" '!d && /^worktree /{p=substr($0,10)} !d && $0 == "branch " b {print p; d=1}'
}

# git__set_aside_cmd <dir> <remote> <branch> <name> — prints the command that keeps local <branch>'s commits on a new
# branch <name> and puts local <branch> back on <remote>/<branch>. From the checkout the session is in, two `git switch` forms
# (the branch is held there, or by no checkout: a third switch returns to where the session was); from another checkout, a branch
# at <name> and `reset --keep` in the worktree that holds <branch> (the operator's act), so that a reset never moves the wrong branch.
git__set_aside_cmd() {
  local dir="$1" remote="$2" branch="$3" name="$4" holder qd qh here cur
  printf -v qd '%q' "$dir"
  holder="$(git__worktree_holding "$dir" "$branch")"
  here="$(git rev-parse --show-toplevel 2>/dev/null || true)"
  if [ -z "$holder" ] || [ "$holder" = "$here" ]; then
    # from the checkout the session is in: two switches, no wrapper (the branch is held here, or by no checkout)
    if [ -n "$holder" ]; then
      printf '%s' "git switch -c $name $branch && git switch -C $branch $remote/$branch"
    else
      cur="$(git symbolic-ref -q --short HEAD 2>/dev/null || true)"; [ -n "$cur" ] || cur="--detach $(git rev-parse HEAD 2>/dev/null || true)"
      printf '%s' "git switch -c $name $branch && git switch -C $branch $remote/$branch && git switch $cur"
    fi
  elif [ -n "$holder" ]; then
    printf -v qh '%q' "$holder"
    # kit-route: git -C => the operator's act, named so on this line
    printf '%s' "git -C $qd branch $name $branch && git -C $qh reset --keep $remote/$branch   # the operator's act: file it through ./scripts/ask.sh and carry on"
  fi
}

# git__merge_then_push_cmd <dir> <remote> <branch> — prints the command that merges <remote>/<branch> into local
# <branch> and pushes it: in the worktree that holds <branch>, else after switching <dir>'s checkout to it. Always the operator's act.
git__merge_then_push_cmd() {
  local dir="$1" remote="$2" branch="$3" holder qd qh
  printf -v qd '%q' "$dir"
  holder="$(git__worktree_holding "$dir" "$branch")"
  if [ -n "$holder" ]; then
    printf -v qh '%q' "$holder"
    # kit-route: git -C => the operator's act, named so on this line
    printf '%s' "git -C $qh merge $remote/$branch && git -C $qh push $remote $branch   # the operator's act: file it through ./scripts/ask.sh and carry on"
  else
    # kit-route: git -C => the operator's act, named so on this line
    printf '%s' "git -C $qd switch $branch && git -C $qd merge $remote/$branch && git -C $qd push $remote $branch   # the operator's act: file it through ./scripts/ask.sh and carry on"
  fi
}

# git_report_ahead_behind <dir> <remote> <branch> — the "looks-pushed" check. A board move
# pushes its own commit via the kanban worktree; a hand-made trunk commit in the OPERATOR'S
# checkout stays local and looks pushed. Reports <dir>'s ahead/behind against <remote>/<branch>.
# Read-only: fetches, never resets or pushes.
git_report_ahead_behind() {
  local dir="$1" remote="$2" branch="$3"
  git -C "$dir" fetch "$remote" "$branch" --quiet 2>/dev/null || {
    echo "Note: git_report_ahead_behind: could not fetch $remote/$branch (offline?) — ahead/behind unknown." >&2
    return 0
  }
  local counts ahead behind
  counts="$(git -C "$dir" rev-list --left-right --count "$remote/$branch...$branch" 2>/dev/null)" || return 0
  behind="$(printf '%s' "$counts" | awk '{print $1}')"
  ahead="$(printf '%s' "$counts" | awk '{print $2}')"
  if [ "${ahead:-0}" != "0" ] && [ "${behind:-0}" != "0" ]; then
    echo "Warning: '$dir' local $branch is ${ahead} commit(s) AHEAD of $remote/$branch and NOT pushed, and ${behind} BEHIND it (the looks-pushed check)." >&2
    echo "         A plain push is rejected; merge first, then push: $(git__merge_then_push_cmd "$dir" "$remote" "$branch")" >&2
  elif [ "${ahead:-0}" != "0" ]; then
    echo "Warning: '$dir' local $branch is ${ahead} commit(s) AHEAD of $remote/$branch and NOT pushed (the looks-pushed check)." >&2
    # kit-route: git push $remote $branch => the operator's act, named so on this line
    echo "         Push it: git push $remote $branch   # the operator's act: file it through ./scripts/ask.sh and carry on" >&2
  else
    # Names the tree it read: an all-clear without a subject reads as a global clearance.
    echo "Ahead/behind $remote/$branch in '$dir': ahead=${ahead:-0} behind=${behind:-0} — nothing local left unpushed THERE." >&2
  fi
}

# git_refuse_unpublished_trunk <dir> <remote> <branch> — the same question as the check above, asked
# BEFORE a landing: refuses (kit_refuse, status 1) while local <branch> holds commits <remote>/<branch>
# lacks, because the landing goes on the remote's tip beside them and local <branch> then cannot follow
# it. `trunk-ahead` when the remote holds nothing local lacks, `trunk-diverged` when it holds some. The refusal cannot
# know whether those commits were reviewed, so its Next: sets them aside on a branch to land through finish-pr.sh
# (a hand merge into the trunk must not reach the remote past the gate), and only its second route pushes them.
# Compares the two REFS in <dir> after a fetch, never <dir>'s checked-out HEAD, so it reads the same
# wherever <branch> is checked out. A diverged Next: runs the merge in the worktree that holds <branch>;
# where none does, it switches <dir>'s checkout to <branch> first (git refuses if that would lose edits). Offline it reads the last fetched ref and says so. Behind-only and
# equal return 0, as does a repository with no local <branch> or no <remote>/<branch> to compare.
# Changes nothing. Needs lib/refuse.sh loaded (kanban-worktree.sh sources it).
git_refuse_unpublished_trunk() {
  local dir="$1" remote="$2" branch="$3" stale="" counts behind ahead fix qd name aside
  GIT_TERMINAL_PROMPT=0 git -C "$dir" fetch "$remote" "$branch" --quiet 2>/dev/null \
    || stale=" (read from the last fetch: the fetch of $remote/$branch failed)"
  counts="$(git -C "$dir" rev-list --left-right --count "refs/remotes/$remote/$branch...refs/heads/$branch" 2>/dev/null)" || return 0
  behind="${counts%%[[:space:]]*}"
  ahead="${counts##*[[:space:]]}"
  [ "${ahead:-0}" -gt 0 ] || return 0
  local unpushed; unpushed="$(git -C "$dir" log --format='         %h %s' -n 5 "refs/remotes/$remote/$branch..refs/heads/$branch" 2>/dev/null)" || unpushed=""
  printf -v qd '%q' "$dir"
  name="$branch-unlanded-$(git -C "$dir" rev-parse --short=7 "refs/heads/$branch" 2>/dev/null)"   # card-read-exempt: the trunk's own ref, not a card's branch
  aside="$(git__set_aside_cmd "$dir" "$remote" "$branch" "$name")"
  if [ "${behind:-0}" -eq 0 ]; then
    # kit-route: git push $remote $branch => the operator's act, named so in this Next:
    kit_refuse 1 trunk-ahead \
      "Error: local '$branch' is $ahead commit(s) ahead of $remote/$branch and not pushed$stale. A landing now goes on $remote/$branch's tip beside them: a second history, and local '$branch' then diverges from it. Nothing was changed." \
      "       Unpushed, newest first, up to 5:" \
      "$unpushed" \
      "Next: if any of them did not land through the gate (a branch merged into local '$branch' by hand, or anything unreviewed), set them aside on '$name', put local '$branch' back on $remote/$branch, run the same command again, and land '$name' with ./scripts/finish-pr.sh <ID> --branch $name:  $aside" \
      "       If that line stops after its first step (a step refused over an edit of yours), '$name' already holds the commits: run only the steps after the first, or run the whole line again with a new name in place of '$name'." \
      "       Only if every listed commit was meant for '$branch' as it is, pushing them is the operator's act: file it through ./scripts/ask.sh and carry on; then run the same command again:  git push $remote $branch"
  fi
  fix="$(git__merge_then_push_cmd "$dir" "$remote" "$branch")"
  # kit-route: $fix => the operator's act, named so in this Next:
  kit_refuse 1 trunk-diverged \
    "Error: local '$branch' has $ahead commit(s) $remote/$branch lacks, and $remote/$branch has $behind that local '$branch' lacks$stale. A landing now goes on $remote/$branch's tip and cannot be fast-forwarded into local '$branch'. Nothing was changed." \
    "       Unpushed, newest first, up to 5:" \
    "$unpushed" \
    "Next: if any of them did not land through the gate (a branch merged into local '$branch' by hand, or anything unreviewed), set them aside on '$name', put local '$branch' back on $remote/$branch, run the same command again, and land '$name' with ./scripts/finish-pr.sh <ID> --branch $name:  $aside" \
    "       If that line stops after its first step (a step refused over an edit of yours), '$name' already holds the commits: run only the steps after the first, or run the whole line again with a new name in place of '$name'." \
    "       Only if every listed commit was meant for '$branch' as it is, merging and pushing them is the operator's act: file it through ./scripts/ask.sh and carry on; then run the same command again:  $fix"
}
