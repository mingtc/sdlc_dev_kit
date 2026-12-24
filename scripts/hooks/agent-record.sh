#!/usr/bin/env bash
# KIT-CLASS: KIT — records which agent made each commit, around every Bash call.
# See process/contracts/agent-record.md.
#
# Wired in .claude/settings.json.example as PreToolUse(Bash) `agent-record.sh pre`, and as
# PostToolUse(Bash) and PostToolUseFailure(Bash) `agent-record.sh post`. The harness passes the
# event as JSON on stdin; this reads `tool_use_id`, `cwd`, `session_id` and `agent_id` (present
# only for a dispatched agent; its absence is the session's own thread, recorded as `main`).
#
#   pre   snapshot every branch and remote-tracking tip and every worktree's HEAD, keyed by
#         tool_use_id, under the repository's git directory.
#   post  take the commits reachable from a tip that moved and not from the snapshot, keep only
#         those some worktree's HEAD reflog shows this repository CREATING (commit, cherry-pick,
#         revert, am, a rebase's pick, a merge or a pull that made a merge commit: that commit only,
#         read by lib/agent-record.sh's kit_agent_merges_made_here: git's own merge subject, by its suffix)
#         — a fetched or pulled commit is not the caller's, and a fast-forward makes none — and add
#         `agent=<id> session=<id>` to each one's record (lib/agent-record.sh), unless the commit's
#         git record says another session made it (below).
#
# ANOTHER SESSION'S COMMIT. Two calls running at once both see a commit appear, and both used to claim
# it: ambiguous, so the landing refused it. Where the two calls are two SESSIONS the git record settles
# it: githooks/post-commit wrote refs/kit-agent-git/<sha> inside the committing call, before any post
# runs, keyed by the committer's lineage (kit_agent_lineage_key) with every stable ancestor's key beneath
# it (`lineage=` lines; a commit whose session a variable names has its key as a `key=` line, and one with
# Claude's own id is told by that id, which the payload has too), and this hook has a lineage of its own, the same session process. A post whose own
# key is stable skips a commit whose git record holds a stable key when its own is none of the record's
# keys. So a commit this session made through a long-lived program (a `make` older than ten minutes, whose
# key is the identity) is still claimed: the session's key is on its lineage. Anything less certain claims
# as before: no git record, an `unstable` one, or an unstable key here (a session younger than ten minutes,
# a per-call launcher). Two agents of ONE session share a key, so their overlapping calls still both claim
# and the landing still refuses the commit.
#
# It rewrites nothing, blocks nothing and prints nothing: all output is discarded and it always
# exits 0, so a defect here can never stop a Bash call. A payload it cannot read records nothing.
set -u

mode="${1:-}"
payload="$(cat 2>/dev/null || true)"
exec >/dev/null 2>&1

# The harness writes JSON, and JSON escapes: `\/` for a slash, `\uXXXX` for a character outside ASCII. A value read
# without decoding names no directory, so the hook recorded nothing and said nothing. jq reads the payload when it is
# there; without it (or when it cannot parse the payload) the field is cut out with sed and decoded by _unescape.
_unescape() {   # a JSON string body on stdin → the text it stands for (\\ \" \/ \n \r \t and \uXXXX up to U+FFFF)
  LC_ALL=C awk '
    function hex(h,  k, d, n) { n = 0; h = tolower(h); for (k = 1; k <= length(h); k++) { d = index("0123456789abcdef", substr(h, k, 1)) - 1; if (d < 0) return 63; n = n * 16 + d } return n }
    function utf8(n) { if (n < 128) return sprintf("%c", n); if (n < 2048) return sprintf("%c%c", 192 + int(n / 64), 128 + n % 64); return sprintf("%c%c%c", 224 + int(n / 4096), 128 + int(n / 64) % 64, 128 + n % 64) }
    { s = $0; out = ""
      while ((i = index(s, "\\")) > 0) {
        out = out substr(s, 1, i - 1); c = substr(s, i + 1, 1); s = substr(s, i + 2)
        if (c == "u") { out = out utf8(hex(substr(s, 1, 4))); s = substr(s, 5) }
        else if (c == "n") out = out "\n"
        else if (c == "r") out = out "\r"
        else if (c == "t") out = out "\t"
        else out = out c
      }
      print out s }'
}
_field() {   # a top-level JSON string field of the payload, decoded; empty if absent
  local v=""
  if command -v jq >/dev/null 2>&1; then
    v="$(printf '%s' "$payload" | jq -r --arg k "$1" '.[$k] | strings' 2>/dev/null || true)"
  fi
  [ -n "$v" ] || v="$(printf '%s' "$payload" | sed -nE "s/.*\"$1\"[[:space:]]*:[[:space:]]*\"(([^\"\\\\]|\\\\.)*)\".*/\\1/p" | _unescape)"
  printf '%s' "$v"
}

id="$(_field tool_use_id)"
cwd="$(_field cwd)"
case "$id" in ''|*[!A-Za-z0-9_-]*) exit 0 ;; esac
[ -n "$cwd" ] && cd "$cwd" 2>/dev/null || exit 0
gitdir="$(git rev-parse --git-common-dir 2>/dev/null)" || exit 0
gitdir="$(cd "$gitdir" 2>/dev/null && pwd)" || exit 0
dir="$gitdir/kit-agent-pending"
marker="$dir/$id"

_tips() {
  { git for-each-ref --format='%(objectname)' refs/heads refs/remotes  # card-read-exempt: collects every ref tip; resolves no card branch
    git worktree list --porcelain | sed -n 's/^HEAD //p'; } 2>/dev/null | sort -u
}

case "$mode" in
  pre)
    mkdir -p "$dir" 2>/dev/null || exit 0
    # A call whose post never ran leaves its snapshot behind; a day-old one is dropped.
    find "$dir" -type f -mmin +1440 -exec rm -f {} + 2>/dev/null
    _tips > "$marker" 2>/dev/null
    ;;
  post)
    [ -f "$marker" ] || exit 0
    # shellcheck source=../lib/agent-record.sh
    . "$(dirname "$0")/../lib/agent-record.sh" 2>/dev/null || { rm -f "$marker"; exit 0; }
    agent="$(_field agent_id)"; [ -n "$agent" ] || agent=main
    session="$(_field session_id)"; [ -n "$session" ] || session=unknown
    now="$(_tips)"
    new="$(printf '%s\n' "$now" | grep -vxF -f "$marker")"
    if [ -n "$new" ]; then
      # shellcheck disable=SC2046  # one sha per word, by construction
      created="$(git rev-list $new --not $(cat "$marker") 2>/dev/null)"
      made="$(git worktree list --porcelain 2>/dev/null | sed -n 's/^worktree //p' | while IFS= read -r w; do
                git -C "$w" reflog show --format='%H %gs' HEAD 2>/dev/null \
                  | grep -E '^[0-9a-f]+ (commit( \((amend|initial|merge)\))?|cherry-pick|revert|am|[a-z -]*rebase[a-z -]* \((pick|reword|edit|squash|fixup|continue)\)): ' \
                  | cut -d' ' -f1
                kit_agent_merges_made_here "$w"
              done | sort -u)"
      own=""   # this hook's lineage key, read once and only for a commit that has a git record
      _another_session() {   # <sha> — 0 when <sha>'s git record holds a stable lineage key and this hook's own key is none of its keys
        local body line other=1
        body="$(kit_agent_record_body . "$KIT_AGENT_GIT_NS/$1")" || return 1
        # Claude's own session id, where the commit's record holds one: the payload has it too, and no process has to be read.
        while IFS= read -r line; do
          case "$line" in "agent="*" session="*) ;; *) continue ;; esac
          case "+${line##* session=}+" in *"+claude:${session//[!A-Za-z0-9._:@-]/_}+"*) return 1 ;; *"+claude:"*) return 0 ;; esac
        done <<< "$body"
        [ -n "$own" ] || own="$(kit_agent_lineage_key "$$")"
        [ "$own" != unstable ] || return 1
        while IFS= read -r line; do
          case "$line" in
            "agent=git session=$own"|"lineage=$own") return 1 ;;
            "agent=git session=unstable") ;;
            "agent=git session="?*|"key="?*) other=0 ;;
          esac
        done <<< "$body"
        return "$other"
      }
      printf '%s\n' "$created" | while IFS= read -r sha; do
        [ -n "$sha" ] || continue
        case $'\n'"$made"$'\n' in
          *$'\n'"$sha"$'\n'*) _another_session "$sha" || kit_agent_claim "$PWD" "$sha" "$agent" "$session" ;;
        esac
      done
    fi
    rm -f "$marker"
    ;;
esac
exit 0
