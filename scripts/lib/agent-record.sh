#!/usr/bin/env bash
# KIT-CLASS: KIT — which agent made a commit: the record, its transport, and the landing check.
# See process/contracts/agent-record.md.
#
# THE RECORD. One ref per commit, refs/kit-agent/<commit-sha>, pointing at a blob of one or more
# lines `agent=<id> session=<id>`, or at a parentless commit whose tree holds that blob as `record`
# (the form a host that takes only commits at refs outside refs/tags accepts; read here, not yet written). The agent id is the harness's per-agent id for a dispatched
# agent and `main` for a session's own thread; the session id is the harness session's. The
# IDENTITY is the pair: `main` in two sessions is two identities (a fresh top-level session is a
# separate reviewer), and two dispatched agents in one session are two identities (an orchestrated
# run's Dev and QA legs). scripts/hooks/agent-record.sh writes the record around every Bash call;
# nothing else in the kit writes it. A commit claimed by two identities (two Bash calls running at
# once, both seeing it appear) carries both lines and is AMBIGUOUS: the check below reads a code
# commit so claimed as its set of claimants (its author is one of them) and a verdict commit so
# claimed as UNRUNNABLE, never either as unrecorded and never by guessing. A call of another session does not claim a commit whose git record
# holds a stable lineage key not its own (the hook says how), so where that record can tell, the ambiguity left is two agents of one session.
#
#   kit_agent_claim <repo> <sha> <agent> <session> [<namespace> [<more lines>]]
#     Adds this agent's line to <sha>'s record (creating it), and <more lines> with it (the git
#     record's `key=` and `lineage=` lines). Compare-and-swap on the ref, so two writers at once never lose a
#     line. Returns non-zero only when every attempt lost the race.
#
#   kit_agent_record_body <repo> <ref or object>
#     Prints the record's lines in either form, deciding by the object's type: a blob is the record,
#     a commit holds it at `<ref>:record`. Anything else, or no such object, prints nothing and returns
#     non-zero: no record, never a guess. Every reader of a record reads through it; one that reads a
#     ref among others ends that read with `|| :`, since under pipefail the loop's last status is the
#     pipeline's, and a caller under set -e would exit with nothing printed on a ref that is no record.
#
#   kit_agent_of <repo> <sha>
#     Prints <sha>'s ONE NAME as `<kind> agent=<id> session=<id>`: the harness hook's record where there is one (kind `hook`),
#     else the git hook's (_kit_agent_kind's kinds); the local record and the one fetched from the remote are read together.
#     Several lines = several calls claimed the commit. Nothing printed = no record.
#
#   kit_agent_records_push <repo> <remote>
#     Pushes refs/kit-agent/* to <remote>. Never fatal: a record the remote already holds with
#     other content is rejected without --force (by design: a record is not rewritten remotely),
#     and that is reported in one line on stderr, as is a remote that rejects the refs outright
#     (a host that takes only commits at refs outside refs/tags, or any other refusal, quoted).
#
#   kit_agent_records_fetch <repo> <remote>
#     Fetches <remote>'s refs/kit-agent/* into refs/kit-agent-remote/*, never over the local
#     records. Never fatal.
#
#   kit_agent_landing_check <repo> <trunk-rev> <card-id> <branch> [<card-root> [<declared-hat> <role> [<unchecked reason>]]]
#     Refuses (kit_refuse 1 qa-verdict-same-agent) when the name of the QA-verdict commit is one of the names of a commit the
#     branch has beyond the trunk (<trunk-rev>..<branch>). The QA-verdict commit is the newest commit on <trunk-rev> that changed the card's `## QA Verdict`
#     section; the card is <card-root>/<column>/<card-id>-*.md, found by id in each tree (<card-root> defaults to `progress`; a
#     slice's is `progress/subtasks/<parent>`). Names of two kinds are not compared, but for a variable's against another session's process (_kit_agent_apart): there, and where a commit has no name, it prints
#     `AGENT_CHECK: UNRUNNABLE — <why>` and REFUSES (kit_refuse 1 agent-check-unrunnable), never a pass. The one way past that is the
#     8th argument, the reason of `--unchecked "<reason>"`: the landing goes on, prints `AGENT_CHECK: UNCHECKED — <reason>` and sets
#     KIT_AGENT_CHECK_UNCHECKED_USED=1 so the caller writes the reason into the squash body and the card's Activity line. It never waives
#     qa-verdict-same-agent. A slice whose branch has no commit of its own has no code to compare: not applicable, 0.
#     With a <declared-hat> and a <role> (the 6th and 7th arguments) it also refuses (qa-verdict-seat-hat)
#     a verdict whose commit is recorded `agent=main`, the session's own thread, when the hat is not the
#     role the landing signs as (compared on the hat's first word, without regard to case). A dispatched leg
#     declares no hat and inherits the seat's, so the hat alone proves nothing: the leg's verdict commit is
#     recorded to the leg and lands under the seat's hat. No record is UNRUNNABLE, which refuses (above).

# THE GIT RECORD, FOR A COMMIT THE HARNESS HOOKS DID NOT SEE. scripts/githooks/post-commit writes refs/kit-agent-git/<sha> with one line `agent=<id> session=<id>` taken from the harness's own
# variables where it exports them (KIT_SESSION_ID, and KIT_AGENT_ID, which defaults to `main`) and otherwise from the commit's PROCESS LINEAGE: the nearest ancestor of the committing process that
# is not a shell, git or a transparent wrapper, as `<pid>@<its start time in UTC>@<machine id>` (kit_agent_lineage_key; the machine id is the machine-id file or the platform UUID, never a hostname, and with none the key is unstable). The walk calls `ps` and `ioreg` by absolute path and no other external tool, so a commit made under `env -i` or a short PATH keys the same session as a plain one. That claims one thing only: the verdict commit and the code commits did not come from
# one lineage. It catches the accident (one session made both) and not the adversary (setsid, a fresh `claude -p`, another OS user change a lineage; nohup does not, it is skipped); a different OS user or a container
# is the strong tier and needs no mechanism. An ancestor younger than 600 s is not a session (every intermediate that holds one git command for one tool call lives no longer than the harness's own
# foreground limit), so the key is `unstable`, which reads as UNRUNNABLE and never as a second agent. Long-lived shared ancestors (a tmux server, an editor's pty host, the extension host when a human
# commits from its terminal) make two terminals share a key and fail closed; a Windows-hosted harness with WSL as its shell has no stable ancestor at all (a fresh Relay for each call) and reads
# UNRUNNABLE, its route being the hook record or the two variables. Beneath a stable identity the record also holds one `lineage=<key>` line for every ancestor on the
# chain that is old enough to have a key (kit_agent_lineage_keys). kit_agent_of takes none of them (it reads `agent=<id> session=<id>` lines alone); the Claude hook's post reads them to tell its
# own session's commit, made through a long-lived program such as `make` whose key is the identity, from another session's. Beneath an identity from a variable the nearest one
# is also a `key=` line, which the landing reads where one agent's name stands on two commits (kit_agent_landing_check).

# The hat file's path is named in a refusal below; lib/hat-file.sh is its one definition. Sourcing it twice is harmless.
# shellcheck source=hat-file.sh
[ -r "$(dirname "${BASH_SOURCE[0]}")/hat-file.sh" ] && . "$(dirname "${BASH_SOURCE[0]}")/hat-file.sh"
# kit-init.sh takes lib/agent-form.sh through this file.
# shellcheck source=agent-form.sh
[ -r "$(dirname "${BASH_SOURCE[0]}")/agent-form.sh" ] && . "$(dirname "${BASH_SOURCE[0]}")/agent-form.sh"

# THE AGENTS' OWN SESSION VARIABLES, one row an agent: its name here, the variable that holds its session's id, the one that holds its leg's (a dispatched agent's; `-` where its legs share the session's), and how
# the row is known, with the date: `live` (seen in a commit's hook under that agent) or `source` (read, not tried). A variable that is absent falls through to the process lineage; one that names a session and
# its legs alike refuses an honest landing, which is seen. A NAME ANOTHER PROGRAM COULD SET IS NOT ADDED UNTIL A RECORDED SESSION SHOWS IT (Goose's AGENT_SESSION_ID): in an .env or a shell profile it would
# name one session twice, or two terminals alike. The one list: kit_agent_git_identity reads it, and the self-test unsets every variable in it.
KIT_AGENT_TABLE='claude CLAUDE_CODE_SESSION_ID - live 2026-12-24 2.1.355
codex CODEX_SESSION_ID CODEX_THREAD_ID source 2026-12-23 0.180.0, whose binary holds both names
antigravity ANTIGRAVITY_ROOT_CONVERSATION_ID ANTIGRAVITY_CONVERSATION_ID live 2026-12-23 1.6.3
opencode OPENCODE_SESSION_ID - source 2026-12-23
qwen QWEN_CODE_SESSION_ID QWEN_CODE_AGENT_ID source 2026-12-23'

KIT_AGENT_NS="refs/kit-agent"
KIT_AGENT_REMOTE_NS="refs/kit-agent-remote"
KIT_AGENT_GIT_NS="refs/kit-agent-git"
KIT_AGENT_GIT_REMOTE_NS="refs/kit-agent-git-remote"

kit_agent_record_body() {
  local repo="$1" obj="$2" t
  t="$(git -C "$repo" cat-file -t "$obj" 2>/dev/null)" || return 1   # return-class: predicate
  case "$t" in
    blob) git -C "$repo" cat-file blob "$obj" 2>/dev/null ;;
    commit) git -C "$repo" cat-file blob "$obj:record" 2>/dev/null ;;
    *) return 1 ;;   # return-class: predicate
  esac
}

kit_agent_claim() {
  local repo="$1" sha="$2" agent="$3" session="$4" ns="${5:-$KIT_AGENT_NS}" extra="${6:-}" ref old body blob try=0
  ref="$ns/$sha"
  while [ "$try" -lt 5 ]; do
    try=$((try + 1))
    old="$(git -C "$repo" rev-parse -q --verify "$ref" 2>/dev/null || true)"
    body="$( { [ -z "$old" ] || kit_agent_record_body "$repo" "$old"
               printf 'agent=%s session=%s\n' "$agent" "$session"
               [ -z "$extra" ] || printf '%s\n' "$extra"; } | sort -u )"
    blob="$(printf '%s\n' "$body" | git -C "$repo" hash-object -w --stdin 2>/dev/null)" || return 1   # return-class: internal
    [ "$blob" != "$old" ] || return 0
    git -C "$repo" update-ref "$ref" "$blob" "$old" 2>/dev/null && return 0
  done
  return 1   # return-class: internal
}

kit_agent_of() {
  local ids
  ids="$(_kit_agent_ids_in "$1" "$2" claude)"
  if [ -n "$ids" ]; then printf '%s\n' "$ids" | sed 's/^/hook /'; else _kit_agent_git_name "$1" "$2"; fi
}

# _kit_agent_git_name <repo> <sha> — the name the git hook gave, whatever the harness recorded.
_kit_agent_git_name() {
  local i
  _kit_agent_ids_in "$1" "$2" git | while IFS= read -r i; do printf '%s %s\n' "$(_kit_agent_kind "$i")" "$i"; done
}

# THE KEY WALK CALLS NO TOOL BY A BARE NAME. A commit made under `env -i` or a short PATH (`PATH=/usr/bin:/bin`) must key the same session as one made plainly, and a tool that is only found on the caller's PATH
# (ioreg lives in /usr/sbin on macOS) would be found by one and not the other, and the key would move with whichever fallback stood in. So `ps` and `ioreg` are run by absolute path, everything else here
# is a shell builtin, and where a tool is missing there is no key: unstable, which reads as UNRUNNABLE, never a weaker identity. KIT_AGENT_PS, KIT_AGENT_MACHINE_ID_FILES and KIT_AGENT_IOREG name another
# `ps`, id files (one a line) and platform tool for the self-test; they name a path, and anything an author sets there he could set in KIT_SESSION_ID.
_kit_agent_ps() {
  local p="${KIT_AGENT_PS:-}"
  if [ -z "$p" ]; then for p in /bin/ps /usr/bin/ps; do [ -x "$p" ] && break; done; fi
  [ -x "$p" ] || return 1   # return-class: internal
  LC_ALL=C TZ=UTC "$p" "$@"
}

# _kit_agent_machine_id — a name for this machine that does not move with its network: the machine-id file (Linux, WSL: /etc/machine-id, then /var/lib/dbus/machine-id), else the platform UUID (macOS, from
# /usr/sbin/ioreg by absolute path); NOTHING when there is none (never the hostname, which moves). Made of characters a record line holds.
_kit_agent_machine_id() {
  local id="" f line io="${KIT_AGENT_IOREG:-/usr/sbin/ioreg}"
  while IFS= read -r f; do
    [ -r "$f" ] || continue
    read -r id < "$f" 2>/dev/null || id=""
    [ -z "$id" ] || break
  done <<< "${KIT_AGENT_MACHINE_ID_FILES:-/etc/machine-id$'\n'/var/lib/dbus/machine-id}"
  if [ -z "$id" ] && [ -x "$io" ]; then
    while IFS= read -r line; do
      case "$line" in *'"IOPlatformUUID"'*) id="${line#*= \"}"; id="${id%\"*}"; break ;; esac
    done < <("$io" -rd1 -c IOPlatformExpertDevice 2>/dev/null)
  fi
  printf '%s' "${id//[!A-Za-z0-9._-]/_}"
}

# _kit_agent_ids_in <repo> <sha> <claude|git> — the distinct identities recorded for <sha> in ONE namespace (the Claude hook's refs/kit-agent plus its fetched copy, or the post-commit hook's refs/kit-agent-git plus its fetched copy).
_kit_agent_ids_in() {
  local repo="$1" sha="$2" ns="$3" a b ref
  case "$ns" in claude) a="$KIT_AGENT_NS"; b="$KIT_AGENT_REMOTE_NS" ;; *) a="$KIT_AGENT_GIT_NS"; b="$KIT_AGENT_GIT_REMOTE_NS" ;; esac
  for ref in "$a/$sha" "$b/$sha"; do
    git -C "$repo" rev-parse -q --verify "$ref" >/dev/null 2>&1 || continue
    kit_agent_record_body "$repo" "$ref" || :
  done | sed -n 's/^\(agent=[^ ]* session=[^ ]*\)$/\1/p' | sort -u
}

# _kit_agent_nested <session> <session> — 0 where every agent the first names is in the second (`claude:x` in `claude:x+codex:y`): the two can be one session, with a variable set for one commit alone.
_kit_agent_nested() {
  local p
  for p in ${1//+/ }; do case "+$2+" in *"+$p+"*) ;; *) return 1 ;; esac; done   # return-class: predicate
}

# _kit_agent_beneath <repo> <sha> <key|lineage> — the processes git recorded beneath the name: the nearest one (`key`, under a variable's name alone), or every one (`lineage`).
_kit_agent_beneath() {
  local ref
  for ref in "$KIT_AGENT_GIT_NS/$2" "$KIT_AGENT_GIT_REMOTE_NS/$2"; do kit_agent_record_body "$1" "$ref" || :; done | sed -n "s/^$3=//p" | sort -u
}

# _kit_agent_apart <repo> <sha> <its name> <sha> <its name> — 0 where two names git gave, not one text, are two agents'; 1 where they can be one's. Of one kind they are, unless one agent's name is inside the other's.
# An agent's variable is in every command it runs, so a commit named by its process alone is another's, unless the first one's nearest process is in its chain (a session whose variable was missing for one commit).
_kit_agent_apart() {
  local k="" l
  case "$3$5" in *$'\n'*) return 1 ;; esac   # return-class: predicate
  case "${3%% *}/${5%% *}" in
    own/own) [ "${3##* session=}" = "${5##* session=}" ] || { ! _kit_agent_nested "${3##* session=}" "${5##* session=}" && ! _kit_agent_nested "${5##* session=}" "${3##* session=}"; } ;;   # one session, two agents it names itself
    kit/kit|process/process) return 0 ;;
    own/process) k="$(_kit_agent_beneath "$1" "$2" key)"; l="$(_kit_agent_beneath "$1" "$4" lineage)"
      case "$k" in ''|*$'\n'*) return 1 ;; esac   # return-class: predicate
      case $'\n'"$l"$'\n' in $'\n\n'|*$'\n'"$k"$'\n'*) return 1 ;; esac ;;   # return-class: predicate
    process/own) _kit_agent_apart "$1" "$4" "$5" "$2" "$3" ;;
    *) return 1 ;;   # return-class: predicate
  esac
}

# _kit_agent_walk <pid> <first|all> — the walk behind both functions below. `first` prints the key of the nearest ancestor that is not a shell, git or a transparent wrapper, and nothing (status 1)
# where that ancestor is younger than 600 s or there is no machine id. `all` goes on past each ancestor to the end of the chain and prints the key of EVERY such ancestor that is old enough, nearest first.
_kit_agent_walk() {
  local pid="$1" all="$2" i=0 row ppid l1 l2 l3 l4 l5 comm base e d h m sec age host="" found=1
  while [ "$i" -lt 40 ] && [ -n "$pid" ] && [ "$pid" -gt 1 ] 2>/dev/null; do
    i=$((i + 1))
    row="$(_kit_agent_ps -o ppid=,lstart=,comm= -p "$pid" 2>/dev/null || true)"
    [ -n "$row" ] || break
    read -r ppid l1 l2 l3 l4 l5 comm <<< "$row"
    base="${comm##*/}"; base="${base#-}"; case "$base" in *\([0-9]*\)) base="${base%\(*}" ;; esac
    case "$base" in
      sh|bash|zsh|dash|fish|ksh|git|env|timeout|gtimeout|nohup|xargs|nice|stdbuf|sudo) pid="$ppid"; continue ;;
    esac
    e="$(_kit_agent_ps -o etime= -p "$pid" 2>/dev/null || true)"; e="${e// /}"
    [ -n "$e" ] || break
    case "$e" in *[!0-9:-]*) break ;; esac
    d=0; case "$e" in *-*) d="${e%%-*}"; e="${e#*-}" ;; esac
    h=0; m=0; sec=0
    case "$e" in
      *:*:*) h="${e%%:*}"; e="${e#*:}"; m="${e%%:*}"; sec="${e#*:}" ;;
      *:*) m="${e%%:*}"; sec="${e#*:}" ;;
      *) sec="$e" ;;
    esac
    age=$(( 10#${d:-0} * 86400 + 10#${h:-0} * 3600 + 10#${m:-0} * 60 + 10#${sec:-0} )) 2>/dev/null || break
    if [ "$age" -ge 600 ]; then
      [ -n "$host" ] || host="$(_kit_agent_machine_id)"
      [ -n "$host" ] || break
      printf '%s@%s_%s_%s_%s_%s@%s\n' "$pid" "$l1" "$l2" "$l3" "$l4" "$l5" "$host"; found=0
      [ "$all" = all ] || return 0
    else
      [ "$all" = all ] || break
    fi
    pid="$ppid"
  done
  return "$found"   # return-class: predicate
}

kit_agent_lineage_key() {
  _kit_agent_walk "$1" first || printf 'unstable\n'
}

# kit_agent_lineage_keys <pid> — the key of every ancestor of <pid> that is old enough to be one, nearest first (nothing where there is none). The post-commit hook writes them beneath a stable
# identity (kit_agent_git_lines) as `lineage=<key>` lines, so a Claude hook can tell its own session's commit made through a long-lived program (whose own key is the identity) from another session's.
kit_agent_lineage_keys() {
  _kit_agent_walk "$1" all || true
}

# kit_agent_session_vars — every variable an identity is read from, one a line: the two of the kit's own and the table's.
kit_agent_session_vars() {
  local name sv lv how
  printf 'KIT_SESSION_ID\nKIT_AGENT_ID\n'
  while read -r name sv lv how; do printf '%s\n' "$sv"; [ "$lv" = - ] || printf '%s\n' "$lv"; done <<< "$KIT_AGENT_TABLE"
}

# _kit_agent_own_identity — the identity line the agents' own variables give, nothing (status 1) where none is set. EVERY agent whose variable is set is in it, in the table's order, joined by `+`: an agent started
# from another's shell inherits the outer one's variable, and the first alone would name Codex, started by Claude, as Claude. The agent is each leg that is not its session itself; with none, `main`
# where every agent here names its legs, and `git` where one does not, since the session's own thread and a leg of it cannot be told apart there.
_kit_agent_own_identity() {
  local name sv lv how s l sess="" leg="" none=main
  while read -r name sv lv how; do
    s="${!sv:-}"; [ -n "$s" ] || continue
    sess="${sess}${sess:+"+"}$name:${s//[!A-Za-z0-9._:@-]/_}"
    l=""; [ "$lv" = - ] || l="${!lv:-}"
    if [ -z "$l" ]; then none=git; elif [ "$l" != "$s" ]; then leg="${leg}${leg:+"+"}$name:${l//[!A-Za-z0-9._:@-]/_}"; fi
  done <<< "$KIT_AGENT_TABLE"
  [ -n "$sess" ] || return 1   # return-class: predicate
  printf 'agent=%s session=%s\n' "${leg:-$none}" "$sess"
}

# _kit_agent_kind <identity line> — how a git record names its commit's session: `process` (its lineage key), `own` (an agent's own variable), `kit` (KIT_SESSION_ID) or `unstable` (no name). Two kinds never
# match as text, so a variable set partway through a card would make one session two: _kit_agent_apart says which two can be told apart.
_kit_agent_kind() {
  local name rest
  case "$1" in *" session=unstable") echo unstable; return 0 ;; "agent=git session="[0-9]*@*@*) echo process; return 0 ;; esac
  while read -r name rest; do case "$1" in *" session=$name:"*) echo own; return 0 ;; esac; done <<< "$KIT_AGENT_TABLE"
  echo kit
}

# kit_agent_git_identity <pid> — the line `agent=<id> session=<id>` the post-commit hook writes for a commit made under <pid>: KIT_SESSION_ID (with KIT_AGENT_ID, `main` where unset) when exported,
# else the agents' own variables (KIT_AGENT_TABLE), else `agent=git session=<lineage key>`, `session=unstable` where the key is. Anything the author could type is cleaned of what a record line cannot hold.
kit_agent_git_identity() {
  local k
  if [ -n "${KIT_SESSION_ID:-}" ]; then
    local ai="${KIT_AGENT_ID:-main}" si="$KIT_SESSION_ID"
    printf 'agent=%s session=%s\n' "${ai//[!A-Za-z0-9._:@-]/_}" "${si//[!A-Za-z0-9._:@-]/_}"
    return 0
  fi
  _kit_agent_own_identity && return 0
  k="$(kit_agent_lineage_key "$1")"
  printf 'agent=git session=%s\n' "$k"
}

# kit_agent_git_lines <pid> <identity line> — the lines the post-commit hook writes beneath that identity: every stable ancestor's key as `lineage=`, and, beneath an identity taken from a variable, the
# nearest one's as `key=` too (a process identity is that key already). Nothing where the nearest is unstable.
kit_agent_git_lines() {
  local k
  case "$2" in
    "agent=git session=unstable") return 0 ;;
    "agent=git session="[0-9]*@*@*) ;;
    *) k="$(kit_agent_lineage_key "$1")"; [ "$k" != unstable ] || return 0; printf 'key=%s\n' "$k" ;;
  esac
  kit_agent_lineage_keys "$1" | sed 's/^/lineage=/'
}

# kit_agent_merges_made_here [<dir> [<n>]] — the sha of each merge commit HEAD's reflog in <dir> (default .) records this repository making, one a line, from the newest <n> entries
# (all where unset). An entry is one when its commit has two parents or more and its subject ends as git's own merge message: `: Merge made by the '<strategy>' strategy.`, or
# `: In-index merge`, which `-s resolve` writes. Only that suffix is read: the prefix is the action, which GIT_REFLOG_ACTION or a pull's arguments (a URL, a refspec, a colon) set, and git
# does not translate either message (neither is in its German catalogue). No reset, checkout or fast-forward subject ends so, so a move onto a merge made elsewhere is not one; nor is a
# merge `rebase -r` replays. Both merge hooks read merges through this, the Claude hook (scripts/hooks/agent-record.sh) and scripts/githooks/post-merge.
kit_agent_merges_made_here() {
  git -C "${1:-.}" reflog show ${2:+-n "$2"} --format='%H%x09%P%x09%gs' HEAD 2>/dev/null \
    | awk -F '\t' -v q="'" 'split($2, p, " ") >= 2 && $0 ~ (": (Merge made by the " q "[a-z-]+" q " strategy[.]|In-index merge)$") { print $1 }'
}

kit_agent_records_push() {
  local repo="$1" remote="$2" err act said
  [ -n "$(git -C "$repo" for-each-ref --count=1 --format='x' "$KIT_AGENT_NS/" "$KIT_AGENT_GIT_NS/" 2>/dev/null)" ] || return 0
  err="$(git -C "$repo" push --quiet "$remote" "$KIT_AGENT_NS/*:$KIT_AGENT_NS/*" "$KIT_AGENT_GIT_NS/*:$KIT_AGENT_GIT_NS/*" 2>&1 >/dev/null)" && return 0
  # "needs force": the remote holds a record of that commit with an earlier claim, and it is never overwritten there. No fault, so it is not named, and where nothing else failed nothing is said.
  case "$err" in *"(needs force)"*)
    err="$(printf '%s\n' "$err" | sed -e '/(needs force)$/d' -e '/^error: failed to push some refs/d')"
    grep -Eq '^ *!|^(error|fatal):' <<< "$err" || return 0 ;; esac
  # Every form ends with the leg's act, which is nothing: this follows a trunk push that succeeded. Then what it costs.
  act="Nothing to do here: the trunk push succeeded, and the records stay in this clone."
  # git's own first line that says why: a ref's [rejected] or [remote rejected] line, else its first error: or fatal: line.
  said="$(printf '%s\n' "$err" | sed -n -e '/\[rejected\]/{s/^[[:space:]!]*//;p;q;}' -e '/\[remote rejected\]/{s/^[[:space:]!]*//;p;q;}' -e '/^error:/{p;q;}' -e '/^fatal:/{p;q;}' | tr -s ' ')"
  case "$err" in
    *commit_refs_rules*)
      echo "Note: $remote refuses the agent records (refs/kit-agent/*, refs/kit-agent-git/*): it accepts only commits at refs outside refs/tags, and a record is a blob. $act A landing run from another clone reads AGENT_CHECK: UNRUNNABLE and needs --unchecked \"<reason>\"." >&2 ;;
    *"remote rejected"*"refs/kit-agent"*)
      echo "Note: $remote rejected the agent records (refs/kit-agent/*, refs/kit-agent-git/*); git said: $said. $act A landing run from another clone reads AGENT_CHECK: UNRUNNABLE and needs --unchecked \"<reason>\"." >&2 ;;
    *)
      echo "Note: some agent records (refs/kit-agent/*, refs/kit-agent-git/*) did not reach $remote; git said: ${said:-nothing it could quote}. $act A landing run from another clone cannot read them, and where it reads AGENT_CHECK: UNRUNNABLE it needs --unchecked \"<reason>\"." >&2 ;;
  esac
  return 0
}

kit_agent_records_fetch() {
  local repo="$1" remote="$2"
  git -C "$repo" fetch --quiet "$remote" "+$KIT_AGENT_NS/*:$KIT_AGENT_REMOTE_NS/*" "+$KIT_AGENT_GIT_NS/*:$KIT_AGENT_GIT_REMOTE_NS/*" >/dev/null 2>&1 || true
  return 0
}

# _kit_agent_verdict_section <repo> <rev> <card-id> <card-root> — the card's `## QA Verdict`
# section at <rev> (heading to the next `## ` heading), or nothing when the card is absent there. The heading is the exact
# line the gate reads (lib/qa-gate.sh, `^## QA Verdict[[:space:]]*$`: trailing whitespace, a CRLF line's CR included), so `## QA Verdict (re-review)` is no section here either.
_kit_agent_verdict_section() {
  local repo="$1" rev="$2" id="$3" root="$4" path
  path="$(git -C "$repo" -c core.quotePath=off ls-tree -r --name-only "$rev" -- "$root/" 2>/dev/null \
          | LC_ALL=C awk -v id="$id" -v root="$root/" '!found && index($0, root) == 1 {
              rest = substr($0, length(root) + 1); n = split(rest, p, "/")
              if (n == 2 && index(p[2], id "-") == 1) { print; found = 1 } }')"
  [ -n "$path" ] || return 0
  git -C "$repo" show "$rev:$path" 2>/dev/null \
    | LC_ALL=C awk 'done { next } /^## QA Verdict[[:space:]]*$/ { on = 1; print; next } on && /^## / { done = 1; next } on { print }'
}

# _kit_agent_unrunnable <why> <unchecked reason> [<Next>] — the check could not run. Prints the UNRUNNABLE line, then either returns 0 (the override, or the self-test's lenient seam) or refuses
# agent-check-unrunnable with ONE Next: a review somebody else made lands with that as the reason, and one nobody made is owed first; where the hooks are wired and have not recorded the verdict, it opens with the landing run again, since a record is written when its call ends. The contract's § 3 says why a name can be missing and what
# to set up. The lenient seam is honoured only behind a test-stub guard the production landing path refuses, as the gate command's is; nothing else turns this into a pass.
_kit_agent_unrunnable() {
  local why="$1" unchecked="$2" next="${3:-}"
  echo "AGENT_CHECK: UNRUNNABLE — $why"
  # THE SELF-TEST'S SEAM, never the production route (that is --unchecked). It is honoured only where the landing is already marked a stub: the stub variable beside the stub gate command, which production refuses
  # for the landing and the mover alike; and it is not silent: it writes the UNCHECKED line and the reason into the squash body and the Activity line, so a landing it let through cannot read as checked.
  if [ -z "$unchecked" ] && [ "${KIT_AGENT_CHECK_LENIENT:-}" = 1 ] && { { [ "${FINISH_PR_TEST_ALLOW_STUB:-}" = 1 ] && [ -n "${FINISH_PR_PREMERGE_CMD:-}${FINISH_PR_VERIFY_CMD:-}" ]; } || { [ "${MOVE_ISSUE_TEST_ALLOW_STUB:-}" = 1 ] && [ -n "${MOVE_ISSUE_GATE_CMD:-}" ]; }; }; then
    unchecked="the self-test's lenient seam (nothing was checked)"
  fi
  if [ -n "$unchecked" ]; then KIT_AGENT_CHECK_UNCHECKED_USED=1; KIT_AGENT_CHECK_UNCHECKED_REASON="$unchecked"; echo "AGENT_CHECK: UNCHECKED — $unchecked"; return 0; fi
  if [ -z "$next" ]; then
    next="Next: where an agent or session that wrote none of this code made the review now on the card, land it with that as the reason: ./scripts/finish-pr.sh $id --unchecked \"<reason>\" (a slice: ./scripts/subtask.sh move $id qa_complete --role QA --unchecked \"<reason>\"); the squash body and the card's Activity line keep it. Where none did, have one re-walk the AC on the branch and commit a changed ## QA Verdict table on the trunk first."
    [ -z "$verdict" ] || [ "${v%% *}" = hook ] || ! kit_aform_wired "$repo" agent-record.sh 2>/dev/null || next="Next: if the verdict was committed in this same command, run the landing again by itself: its record is written when the command ends. Otherwise, ${next#Next: }"
  fi
  kit_refuse 1 agent-check-unrunnable \
    "Error: AGENT_CHECK: UNRUNNABLE — $why (agent-check-unrunnable)" \
    "       The same-agent check could not run, and a landing it cannot judge is refused. Why, and what lets it run for the next card: process/contracts/agent-record.md § 3." \
    "$next" \
    "       NOTHING WAS CHANGED."
}

# _kit_agent_said <kit_agent_of's lines> — them on one line, for a message.
_kit_agent_said() { if [ -n "$1" ]; then printf '%s\n' "$1" | sed 's/^[a-z]* //' | paste -sd ';' -; else echo nothing; fi; }

kit_agent_landing_check() {
  local repo="$1" trunk="$2" id="$3" branch="$4" root="${5:-progress}" hat="${6:-}" role="${7:-}" unchecked="${8:-}"
  local c verdict="" new old v v_id a g k sha n_code tip shas route as_git="" cannot="" loose="" bare="" alone="" hits="" hit_ids="" ev_shas="" ev_lead="" ev_alt="" ev_p ev_paths
  local hat_file="${KIT_HAT_FILE_REL:-the hat file, whose path scripts/lib/hat-file.sh defines and which failed to load here (restore it: git checkout \$(git log -1 --format=%h --diff-filter=AM -- scripts/lib/hat-file.sh) -- scripts/lib/hat-file.sh)}"
  KIT_AGENT_CHECK_UNCHECKED_USED=""; KIT_AGENT_CHECK_UNCHECKED_REASON=""

  # A SLICE with no commit of its own (worked on its parent's branch, or before any branch exists) has no code to compare the verdict's agent with: said, and not an UNRUNNABLE. A landing is not that: a branch
  # with nothing beyond the trunk has nothing to squash, and a count git could not give is no answer, so both fall to the check below, which reads no code commit as UNRUNNABLE.
  n_code="$(git -C "$repo" rev-list --count "$trunk..$branch" 2>/dev/null)" || n_code=""
  if [ "$n_code" = 0 ]; then
    case "$root" in
      progress/subtasks/*)
        echo "AGENT_CHECK: not applicable — ${branch} has no commit of its own beyond $trunk, so there is no code to compare the verdict's agent with."
        return 0 ;;
    esac
  fi

  # The verdict commit: the newest trunk commit whose `## QA Verdict` section differs from its
  # parent's. The card is looked up by id in each tree, so a column move is not a change.
  while IFS= read -r c; do
    [ -n "$c" ] || continue
    new="$(_kit_agent_verdict_section "$repo" "$c" "$id" "$root")"
    old="$(git -C "$repo" rev-parse -q --verify "$c^" >/dev/null 2>&1 \
           && _kit_agent_verdict_section "$repo" "$c^" "$id" "$root" || true)"
    if [ -n "$new" ] && [ "$new" != "$old" ]; then verdict="$c"; break; fi
  done <<< "$(git -C "$repo" log --format=%H "$trunk" -- ":(glob)$root/*/${id}-*.md" 2>/dev/null)"

  shas="$(git -C "$repo" rev-list "$trunk..$branch" 2>/dev/null)" || shas=""   # a branch git cannot resolve has no code commit to read: refused below, by name
  tip="$(git -C "$repo" rev-parse --short=9 "$branch" 2>/dev/null || printf '%s' "$branch")"
  if [ -z "$shas" ]; then
    _kit_agent_unrunnable "the branch (tip $tip) has no commit of its own beyond $trunk, so there is no code to compare the verdict with." "$unchecked" \
      "Next: commit and push the card's code on its branch and have QA walk the AC on it, or name the branch that holds it (--branch <name>), then re-run the command that refused."
    return 0
  fi
  if [ -z "$verdict" ]; then
    _kit_agent_unrunnable "no commit on $trunk wrote ${id}'s ## QA Verdict section, so there is no verdict commit to attribute." "$unchecked"
    return 0
  fi
  v="$(kit_agent_of "$repo" "$verdict")"; v_id="${v#* }"
  case "$v" in ''|unstable*|*$'\n'*)
    _kit_agent_unrunnable "the QA verdict commit ${verdict:0:9} has no one name (recorded: $(_kit_agent_said "$v")), so it is not attributable." "$unchecked"
    return 0 ;;
  esac
  route="have an agent or session that made none of these commits re-walk the AC on the branch and commit a changed ## QA Verdict table on the trunk, then "
  if [ -n "$role" ]; then route="${route}land it from there with the $role hat declared (\"$role $id\" in $hat_file); a dispatched agent's lands by re-running the command that refused"; else route="${route}re-run the command that refused"; fi
  [ "${v%% *}" = hook ] || route="$route. Git names a session and not its agents, so not one dispatched from this session, nor a terminal of the same editor or server process"
  route="$route. If that landing answers agent-check-unrunnable, its Next lands it"

  # THE SEAT'S OWN VERDICT UNDER ANOTHER HAT. The reviewer's table written and landed by the thread that is not wearing the reviewer's hat is the
  # separation held in name only; a dispatched leg's verdict commit is recorded to the leg, so it never reaches this arm.
  if [ -n "$hat" ] && [ -n "$role" ] && [ "$(printf '%s' "$hat" | tr 'A-Z' 'a-z')" != "$(printf '%s' "$role" | tr 'A-Z' 'a-z')" ]; then
    case "$v_id" in
      "agent=main session="*)
        kit_refuse 1 qa-verdict-seat-hat \
          "Error: ${id}'s QA verdict (commit ${verdict:0:9}) was committed by a session's own thread, this one or another ($v_id), and this session's declared hat is '$hat', not '$role'." \
          "       A verdict the seat wrote itself and then landed is the checker being the author under another name." \
          "Next: if THIS session is the reviewing one, declare the $role hat first (write \"$role $id\" to $hat_file, before the next change) and run the landing again; a verdict a separate $role session wrote is landed by that $role session. Otherwise the review is still owed: $route." \
          "       NOTHING WAS CHANGED." ;;
    esac
  fi

  # ONE NAME AGAINST ONE NAME (kit_agent_of). The verdict's name among a code commit's is the same agent; a commit several calls claimed is read as all of them, since its author is one. Where the harness recorded
  # one of the two commits, both are read by git's names, which show two sessions (_kit_agent_apart) and never one agent. One agent's variable from two processes is no match: a tool with no variable of its own
  # carries the name of the agent that started it.
  # A match in the harness's record is final, whatever another commit lacks: it names the agent. One in git's names a session, so it refuses only where git named EVERY code commit: beside one the harness
  # recorded, two agents of that session may be at work, and beside one with no name nothing is whole. A refusal --unchecked cannot waive needs records that show one author.
  # Git's names decide a branch only where it named every commit on it (`bare`, `alone`): a program the session started long before, or a second KIT_SESSION_ID, is a name of its own there.
  while IFS= read -r sha; do
    a="$(kit_agent_of "$repo" "$sha")"; k=""
    case "$a" in ''|hook*|unstable*) loose=1 ;; esac
    if [ -n "$a" ] && [ "${a%% *}" = hook ] && [ "${v%% *}" = hook ]; then
      case $'\n'"$a"$'\n' in *$'\n'"$v"$'\n'*) k=same ;; *) case "$(_kit_agent_git_name "$repo" "$sha")" in ''|unstable*|*$'\n'*) bare="$sha" ;; esac ;; esac
    else
      alone=1
      c="$(_kit_agent_git_name "$repo" "$sha")"; g="$(_kit_agent_git_name "$repo" "$verdict")"
      if [ -n "$c" ] && [ "$c" = "$g" ]; then
        k=same
        case "$a:$v" in hook*|*:hook*) k=cannot ;; *:own*) [ "$(_kit_agent_beneath "$repo" "$verdict" key)" = "$(_kit_agent_beneath "$repo" "$sha" key)" ] || k=cannot ;; esac
      else _kit_agent_apart "$repo" "$verdict" "$g" "$sha" "$c" || k=cannot; fi
    fi
    [ "$k" != same ] || { hits="${hits}${hits:+ }$sha"; [ -n "$hit_ids" ] || hit_ids="$a"; }
    [ "$k" != cannot ] || [ -n "$cannot" ] || cannot="${sha:0:9} (recorded: $(_kit_agent_said "$a")"
  done <<< "$shas"
  if [ -n "$hits" ] && [ "${v%% *}" != hook ] && [ -n "$loose" ]; then
    [ -n "$cannot" ] || cannot="$(git -C "$repo" rev-parse --short=9 "${hits%% *}") (recorded: $(_kit_agent_said "$hit_ids")"
    hits=""
  fi
  [ -z "$bare" ] || [ -z "$alone" ] || [ -n "$cannot" ] || cannot="${bare:0:9} (git recorded no name for it, and another commit has git's alone"
  if [ -z "$hits" ]; then
    [ -n "$cannot" ] || return 0
    _kit_agent_unrunnable "the names of the QA verdict commit ${verdict:0:9} (recorded: $(_kit_agent_said "$v")) and of code commit $cannot) on the branch (tip $tip) do not say whether one agent made both." "$unchecked"
    return 0
  fi

  # EVIDENCE ONLY. When every branch commit the verdict's identity claimed touches only dev/evidence/<id>/, the likely cause is QA's own
  # evidence committed on the work branch, and the Next names it and its trunk route. Only the Next changes: those commits are still counted
  # (a Dev evidence-only commit by the verdict's identity is authorship too). A merge lists no paths here, so it is never evidence only.
  c=""; ev_shas=1
  for sha in $hits; do
    c="${c}${c:+, }${sha:0:9}"
    ev_paths="$(git -C "$repo" -c core.quotePath=off diff-tree --no-commit-id --name-only -r "$sha" 2>/dev/null)"
    while IFS= read -r ev_p; do case "$ev_p" in "dev/evidence/$id/"?*) : ;; *) ev_shas="" ;; esac; done <<< "$ev_paths"
  done
  if [ -n "$ev_shas" ]; then
    ev_lead="every branch commit by $v_id ($c) touches only dev/evidence/${id}/, so the likely cause is QA's own evidence committed on the work branch, which makes QA an author there: QA's evidence, cited or not, goes on the trunk with ./scripts/register-commit.sh --role QA, never on the work branch. So: "
    ev_alt="       Or drop those commits instead (the operator's act: file it through ./scripts/ask.sh and carry on): commit those files on the trunk with ./scripts/register-commit.sh --role QA, have the branch's Dev remove those commits and push the branch with --force-with-lease (QA does not rewrite a branch it reviewed), then re-run the command that refused."
  fi
  [ "${v%% *}" = hook ] || as_git=", as git recorded it"
  local -a why=("Error: ${id}'s QA verdict (commit ${verdict:0:9}) was committed by the same agent, in the same session, that committed code on the branch (tip $tip)$as_git: $v_id."
    "       The checker must not be the author. Code by it: $c. Re-committing this table under the same agent and session changes nothing.")
  case "$hit_ids" in *$'\n'*)
    why=("Error: ${id}'s QA verdict (commit ${verdict:0:9}) was committed by $v_id, one of the identities that claimed code commit ${c%%,*} on the branch (tip $tip)$as_git: $(_kit_agent_said "$hit_ids")."
      "       Two calls were running when that commit was made, so each claimed it, and its author is one of them. The checker must not be the author. $v_id claimed in all: $c; the agent that re-walks must have run during none of them.") ;;
  esac
  kit_refuse 1 qa-verdict-same-agent "${why[@]}" \
    "Next: ${ev_lead}$route. --unchecked does not waive this refusal." \
    ${ev_alt:+"$ev_alt"} \
    "       NOTHING WAS CHANGED."
}
