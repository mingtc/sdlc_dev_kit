#!/usr/bin/env bash
# KIT-CLASS: KIT — the ONE reader that turns a card's `branch:` value into a revision.
# See process/EXTRACTION.md.
#
# subtask.sh and move-issue.sh (the forks: / QA / Ablation checks at hand-off), kit-upgrade.sh
# (the re-check of open cards) and finish-pr.sh (the landing) all resolve the branch through
# kit_card_branch_rev, so they can never disagree about which code a card's checks read. A
# script that resolves a card's branch another way is a second reader.
#
# kit_card_branch_rev <repo> <branch> [<remote>]
#   Prints the ref holding the branch's tip and returns 0, or prints nothing and returns 1.
#   Order: the local branch first (it is what finish-pr.sh lands), then a remote-tracking ref —
#   <remote>'s alone when <remote> is given, else the first remote that has it. A <remote> of `-`
#   names none: the local branch alone, for a caller that lands or deletes the branch itself.
#   An empty branch, `n/a` and `null` are not branches. The ref must name a commit.
kit_card_branch_rev() {
  local repo="$1" branch="$2" remote="${3:-}" r
  case "$branch" in ''|n/a|null) return 1 ;; esac   # return-class: predicate
  if [ "$remote" = - ]; then
    set -- "refs/heads/$branch"
  elif [ -n "$remote" ]; then
    set -- "refs/heads/$branch" "refs/remotes/$remote/$branch"
  else
    set -- "refs/heads/$branch" $(git -C "$repo" for-each-ref --format='%(refname)' "refs/remotes/*/$branch" 2>/dev/null)
  fi
  for r in "$@"; do
    git -C "$repo" rev-parse --verify -q "$r^{commit}" >/dev/null 2>&1 && { printf '%s' "$r"; return 0; }
  done
  return 1   # return-class: predicate
}

# kit_branch_remote_drift <repo> <branch> <remote>
#   Prints ONE "Warning:" line, and returns 0 either way, when the local branch and <remote>'s remote-tracking
#   tip for it (as last fetched; this never fetches) both resolve and are not the same commit; prints nothing
#   when they agree, when either is absent, or for an empty branch, `n/a` or `null`. It names which side is
#   ahead (the local branch behind, ahead of, or diverged from the fetched tip). A caller that reads only the
#   local branch (finish-pr.sh lands the local branch) calls it once, after the branch resolves, so a QA in a
#   separate clone that is about to land a stale local branch after its Dev's force-push is told, and every
#   check that reads that branch's revision after it shares the one notice. A warning, never a refusal.
kit_branch_remote_drift() {
  local repo="$1" branch="$2" remote="$3" l r how
  case "$branch" in ''|n/a|null) return 0 ;; esac
  l="$(git -C "$repo" rev-parse --verify -q "refs/heads/$branch^{commit}" 2>/dev/null)" || return 0
  r="$(git -C "$repo" rev-parse --verify -q "refs/remotes/$remote/$branch^{commit}" 2>/dev/null)" || return 0
  [ "$l" != "$r" ] || return 0
  if git -C "$repo" merge-base --is-ancestor "$l" "$r" 2>/dev/null; then how="the local branch is BEHIND it"
  elif git -C "$repo" merge-base --is-ancestor "$r" "$l" 2>/dev/null; then how="the local branch is AHEAD of it (commits not pushed)"
  else how="the two have DIVERGED (a force-push, or a rebase on one side)"; fi
  printf '%s\n' "Warning: local branch '${branch}' is at ${l:0:9}, but ${remote}/${branch} (as last fetched) is at ${r:0:9}: ${how}. This landing reads and merges the LOCAL branch. If the remote one is the work to land, update the local branch from it and re-run; if the local one is, this warning is expected. Nothing was refused."
  return 0
}

# kit_squash_subject <role> <id> <title> <suffix> <branch>
#   The ONE spelling of a landing's squash subject, `[<role>] <id>: <title><suffix> (squash-merge <branch>)`, printed without a newline (<suffix> is the
#   gate-stub marker or empty). finish-pr.sh writes its squash commit with it and kit_landed_squash, below, reads that subject back: a change to the form
#   is made here, and the reader's case builds its subjects with this function, so a form the reader no longer matches goes red there.
kit_squash_subject() {
  printf '[%s] %s: %s%s (squash-merge %s)' "$1" "$2" "$3" "$4" "$5"
}

# kit_landed_squashes <repo> <ref> <id> [<card-path> [<branch>]]
#   The ONE search of a trunk ref's log for the squash commits that landed a card: finish-pr.sh's refusal for a branch that is gone,
#   check-board.sh's [f7] and move-issue.sh's qa_complete move all read it, so they cannot answer differently for the same card.
#   Prints `<sha><TAB><subject>` of every match, newest first, and returns 0, or prints nothing and returns 1. Never fetches.
#   A match is a commit on <ref> whose subject starts `[<Role>] <id>: ` and ends `(squash-merge <branch>)`, the form finish-pr.sh writes; a QA-verdict
#   commit, a handover commit and another branch's squash that quotes the id in its title are not matches.
#   <card-path> (the card's path in the folder it sits in, as <ref> holds it) bounds the search to the card's last move into that path and the
#   commits after it: a squash older than the move belongs to an earlier landing of a card that was re-cut, and is not this one. The move itself
#   counts, because a squash whose branch renamed the card's file is the commit that adds that path. A bound with no such move on <ref> finds
#   nothing. <branch> narrows the match to that branch's squash; without it any branch's squash of the id matches.
kit_landed_squashes() {
  local repo="$1" ref="$2" id="$3" card="${4:-}" branch="${5:-}" range add="" log h s rest after n=0
  range="$ref"
  if [ -n "$card" ]; then
    add="$(git -C "$repo" log -1 --no-renames --diff-filter=A --format=%H "$ref" -- "$card" 2>/dev/null || true)"
    [ -n "$add" ] || return 1   # return-class: predicate
    range="${add}..${ref}"
  fi
  log="$(git -C "$repo" log --fixed-strings --grep="] ${id}: " --format='%H%x09%s' "$range" 2>/dev/null || true)"
  [ -z "$add" ] || log="${log}${log:+$'\n'}$(git -C "$repo" log -1 --format='%H%x09%s' "$add" 2>/dev/null || true)"
  while IFS=$'\t' read -r h s; do
    [ -n "$h" ] || continue
    rest="${s#\[}"; [ "$rest" != "$s" ] || continue
    after="${rest#*] }"
    case "$after" in "${id}: "*) : ;; *) continue ;; esac
    if [ -n "$branch" ]; then
      case "$s" in *" (squash-merge ${branch})") : ;; *) continue ;; esac
    else
      case "$s" in *" (squash-merge "*")") : ;; *) continue ;; esac
    fi
    printf '%s\t%s\n' "$h" "$s"
    n=$((n + 1))
  done <<< "$log"
  [ "$n" -gt 0 ] || return 1   # return-class: predicate
}

# kit_landed_squash <repo> <ref> <id> [<card-path> [<branch>]]
#   The newest of kit_landed_squashes' matches, `<sha><TAB><subject>`, the one line finish-pr.sh and [f7] read; returns 1 when there is none.
kit_landed_squash() {
  local all
  all="$(kit_landed_squashes "$@")" || return 1   # return-class: predicate
  printf '%s\n' "${all%%$'\n'*}"
}
