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
#     Prints the DISTINCT identities recorded for <sha>, one `agent=<id> session=<id>` line each:
#     the local record and the one fetched from the remote (refs/kit-agent-remote/), read together.
#     Nothing printed = no record.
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
#     Refuses (kit_refuse 1 qa-verdict-same-agent) when the identity recorded for the QA-verdict
#     commit is one of the identities recorded for the branch's code commits
#     (<trunk-rev>..<branch>), a commit two calls claimed counting as each of them; when every one it claimed touches only
#     dev/evidence/<card-id>/, the Next names QA's own evidence on the work branch and its trunk home, keeps the re-walk as the route,
#     and adds dropping those commits as the operator's act (a force push); the count is the same. The QA-verdict commit is the newest commit on <trunk-rev> that changed
#     the card's `## QA Verdict` section; the card is <card-root>/<column>/<card-id>-*.md, found by
#     id in each tree (<card-root> defaults to `progress`; a slice's is
#     `progress/subtasks/<parent>`). When the verdict commit has no single recorded identity, or a
#     code commit has none in the namespace the verdict's is read in, or the match is git's alone while the harness recorded an agent on one of these commits (cause `untold`; under a verdict with a Claude record, only a match on a code commit with none), nothing can be told: it prints `AGENT_CHECK: UNRUNNABLE — <why>` and REFUSES (kit_refuse 1
#     agent-check-unrunnable, the id on the Error line, a Next by cause, with the override where a review can already be on the card). Never a pass. A commit whose
#     git record says `session=unstable` is unrecorded here, never a second agent. The override is the 8th argument, the
#     reason of `--unchecked "<reason>"`: the landing goes on, prints `AGENT_CHECK: UNCHECKED — <reason>` and sets
#     KIT_AGENT_CHECK_UNCHECKED_USED=1 so the caller writes the reason into the squash body and the card's Activity line;
#     it applies to UNRUNNABLE only and never waives qa-verdict-same-agent. A branch with no commit of its own has no
#     code to compare and the check says so (not applicable) and returns 0.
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
# UNRUNNABLE, its route being the Claude hook record or the two variables. kit_agent_of reads the Claude record alone where a commit has one (it separates legs by agent id) and the git record
# only where it has none; the landing reads the two in turn, by the rules at kit_agent_landing_check, and never compares an identity of one with one of the other. Beneath a stable identity the record also holds one `lineage=<key>` line for every ancestor on the
# chain that is old enough to have a key (kit_agent_lineage_keys). kit_agent_of takes none of them (it reads `agent=<id> session=<id>` lines alone); the Claude hook's post reads them to tell its
# own session's commit, made through a long-lived program such as `make` whose key is the identity, from another session's. Beneath an identity from KIT_SESSION_ID the nearest one is also a `key=` line, and the landing reads both to compare that commit with
# one recorded by its process (_kit_agent_ids_for).

# The hat file's path is named in a refusal below; lib/hat-file.sh is its one definition. Sourcing it twice is harmless.
# shellcheck source=hat-file.sh
[ -r "$(dirname "${BASH_SOURCE[0]}")/hat-file.sh" ] && . "$(dirname "${BASH_SOURCE[0]}")/hat-file.sh"
# Which file wires the hooks is the form's to say (process/AGENT.md), and lib/agent-form.sh is its one reader.
# shellcheck source=agent-form.sh
[ -r "$(dirname "${BASH_SOURCE[0]}")/agent-form.sh" ] && . "$(dirname "${BASH_SOURCE[0]}")/agent-form.sh"
_kit_agent_hooks_wired() { command -v kit_aform_wired >/dev/null 2>&1 && kit_aform_wired "$1" agent-record.sh; }   # <repo> — the record hook is in the project's hook file
_kit_agent_hooks_of() { case "$(kit_aform_hook_file "$1" 2>/dev/null)" in ''|.claude/settings.json) echo Claude ;; *) echo "agent's" ;; esac; }   # <repo> — whose hooks a message names
KIT_AGENT_UNSEEN="a session started outside the project's folder or before the hooks were wired, a terminal, a run_in_background call, git commit-tree"   # where wired hooks record no commit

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
  local repo="$1" sha="$2" ref out
  out="$(for ref in "$KIT_AGENT_NS/$sha" "$KIT_AGENT_REMOTE_NS/$sha"; do
    git -C "$repo" rev-parse -q --verify "$ref" >/dev/null 2>&1 || continue
    kit_agent_record_body "$repo" "$ref" || :
  done | sed -n 's/^\(agent=[^ ]* session=[^ ]*\)$/\1/p' | sort -u)"
  if [ -z "$out" ]; then
    out="$(for ref in "$KIT_AGENT_GIT_NS/$sha" "$KIT_AGENT_GIT_REMOTE_NS/$sha"; do
      git -C "$repo" rev-parse -q --verify "$ref" >/dev/null 2>&1 || continue
      kit_agent_record_body "$repo" "$ref" || :
    done | sed -n 's/^\(agent=[^ ]* session=[^ ]*\)$/\1/p' | sort -u)"
  fi
  [ -z "$out" ] || printf '%s\n' "$out"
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

# _kit_agent_ids_for <repo> <sha> <claude|git> <verdict sha> — what the landing compares for <sha>: _kit_agent_ids_in's lines and, in the git record, one line more where <sha> and the verdict are of UNLIKE
# KINDS (_kit_agent_kind: KIT_SESSION_ID, an agent's own variable, a process), whose identities can never match as strings, or where one's agents are the other's and more (_kit_agent_nested: a variable
# set for one commit and not for the other), or where both carry ONE name from two processes: a tool with no variable of its own, started by an agent, carries that agent's, and so does the agent's own `make`:
#   the verdict's own identity   one nearest process made both, so they are one session;
#   `untold <why>`               one ran inside the other's process, or one named by a variable has no `key=` line: git cannot say.
# Nothing is added where neither chain holds the other's nearest process: those are two sessions, whatever older process they share (an editor, a tmux server). Nor where a commit with no variable was made
# straight under a process ABOVE an agent's: a person in another pane of the tmux server, or terminal of the editor, the agent runs in. The agent's own commits never key to that server: its process is
# nearer, and one younger than 600 s ends the walk (`unstable`). The other way round, a process beneath the agent's, may be the agent's own. Any other two of one kind are compared as they stand.
_kit_agent_ids_for() {
  local repo="$1" sha="$2" ns="$3" verdict="$4" ids vi vb cb vk ck id vn cn untold=""
  ids="$(_kit_agent_ids_in "$repo" "$sha" "$ns")"
  [ -n "$ids" ] || return 0
  printf '%s\n' "$ids"
  [ "$ns" = git ] || return 0
  vi="$(_kit_agent_ids_in "$repo" "$verdict" git)"
  case "$vi" in ''|*$'\n'*|*" session=unstable") return 0 ;; esac
  vb=$'\n'"$(_kit_agent_git_bodies "$repo" "$verdict")"$'\n'; cb=$'\n'"$(_kit_agent_git_bodies "$repo" "$sha")"$'\n'
  while IFS= read -r id; do
    case "$id" in *" session=unstable") continue ;; esac
    vn="$(_kit_agent_kind "$vi")"; cn="$(_kit_agent_kind "$id")"
    [ "$vn" != "$cn" ] || { [ "$vn" = own ] && { [ "$vi" = "$id" ] || _kit_agent_nested "$vi" "$id"; }; } || continue
    vk=""; ck=""
    if [ "$vn" = process ]; then vk="${vi#*session=}"; else case "$vb" in *$'\n'key=*) vk="${vb#*$'\n'key=}"; vk="${vk%%$'\n'*}" ;; esac; fi
    if [ "$cn" = process ]; then ck="${id#*session=}"; else case "$cb" in *$'\n'key=*) ck="${cb#*$'\n'key=}"; ck="${ck%%$'\n'*}" ;; esac; fi
    [ "$vi" != "$id" ] || [ "$vk" != "$ck" ] || continue   # one name, and one process or none at all: the match above stands. A process for one of the two alone tells nothing
    if [ -z "$vk" ] || [ -z "$ck" ]; then untold="untold no process is recorded for one of them"; continue; fi
    [ "$vk" != "$ck" ] || { printf '%s\n' "$vi"; return 0; }
    [ "$vn" != "$cn" ] || [ "$vi" = "$id" ] || continue
    case "$vn:$cn:$vb" in own:process:*) ;; *$'\n'"lineage=$ck"$'\n'*) untold="untold one was made inside the other's process" ;; esac
    case "$cn:$vn:$cb" in own:process:*) ;; *$'\n'"lineage=$vk"$'\n'*) untold="untold one was made inside the other's process" ;; esac
  done <<< "$ids"
  [ -n "$untold" ] || return 0
  # Both made in calls the harness recorded: the Claude record has already told their agents apart, so there is nothing left to ask git.
  [ -z "$(_kit_agent_ids_in "$repo" "$sha" claude)" ] || [ -z "$(_kit_agent_ids_in "$repo" "$verdict" claude)" ] || return 0
  printf '%s\n' "$untold"
}

# _kit_agent_nested <identity line> <identity line> — 0 where one's session is the other's and more (`claude:x` and `claude:x+codex:y`) and they do not name two different legs.
_kit_agent_nested() {
  local a="${1##* session=}" b="${2##* session=}" la="${1#agent=}" lb="${2#agent=}" p
  la="${la%% *}"; lb="${lb%% *}"
  case "$la:$lb" in git:*|*:git|"$lb:$la") ;; *) return 1 ;; esac   # return-class: predicate
  [ "$a" != "$b" ] || return 1   # return-class: predicate
  [ "${#a}" -lt "${#b}" ] || { p="$a"; a="$b"; b="$p"; }
  while [ -n "$a" ]; do
    p="${a%%+*}"; a="${a#"$p"}"; a="${a#+}"
    case "+$b+" in *"+$p+"*) ;; *) return 1 ;; esac   # return-class: predicate
  done
}

# _kit_agent_git_bodies <repo> <sha> — every line of <sha>'s git record, the local one and the fetched one.
_kit_agent_git_bodies() {
  local ref
  for ref in "$KIT_AGENT_GIT_NS/$2" "$KIT_AGENT_GIT_REMOTE_NS/$2"; do
    git -C "$1" rev-parse -q --verify "$ref" >/dev/null 2>&1 || continue
    kit_agent_record_body "$1" "$ref" || :
  done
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

# _kit_agent_kind <identity line> — how that commit's session was named: `process` (its lineage key), `own` (an agent's own variable) or `kit` (KIT_SESSION_ID).
_kit_agent_kind() {
  local name rest
  case "$1" in "agent=git session="[0-9]*@*@*) echo process; return 0 ;; esac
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
  local repo="$1" remote="$2" any err act said
  any="$(git -C "$repo" for-each-ref --count=1 --format='x' "$KIT_AGENT_NS/" "$KIT_AGENT_GIT_NS/" 2>/dev/null)"
  [ -n "$any" ] || return 0
  err="$(git -C "$repo" push --quiet "$remote" "$KIT_AGENT_NS/*:$KIT_AGENT_NS/*" "$KIT_AGENT_GIT_NS/*:$KIT_AGENT_GIT_NS/*" 2>&1 >/dev/null)" && return 0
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

# _kit_agent_route <repo> <code shas, one a line> <card id> <role> [<leg>] — who can review this card so that the landing goes through, and how that review lands. EVERY Next of the check below that names a reviewer
# takes the words from here: a route written by hand forgot, four times, something the code commits' records ask for. It reads every code commit, so it runs only where a refusal is about to print. <leg> is non-empty where
# git tells the verdict's session from every code commit the harness recorded no agent for: an agent dispatched from THAT session lands, one from a younger session or from such a commit's own does not. It sets, in its caller's locals:
#   dark    the code commits no comparison can read, whatever the next verdict is: empty where the harness recorded an agent for every one, else each with no git record or an `unstable` one, and,
#           where commits with no process are named in two ways (one by KIT_SESSION_ID, one by an agent's own variable), the second kind: no one session can be told from both;
#   agents  1 where the harness recorded an agent for every code commit, so an agent dispatched from any session is told from the author;
#   who     the reviewer: with `agents`, a dispatched agent or a fresh session with the hooks on; else a session or terminal git can tell from the author's, named as the code is: with a KIT_SESSION_ID of
#           its own where a commit is recorded by that variable, by the agent's own variable where one is recorded by that, and, where a commit is of another kind than the reviewer's, by a process ten minutes old and not the author's;
#   land    how that review lands: from the session that wrote it, under <role>'s hat, since a verdict by a session's own thread is refused under another (qa-verdict-seat-hat), and with --unchecked over `dark`;
#   route   the two in one sentence; `already` the way past for a review that is already on the card; `later` what to set up so that the next card needs none of this (Claude's settings file only where a Claude session is in it);
#   young, odd  why a commit can lack a usable record here, for the Nexts that say so.
_kit_agent_route() {
  local repo="$1" shas="$2" id="$3" role="$4" leg="${5:-}" sha c g i key proc="" kit="" own="" kit0="" own0="" cross="" bare="" hat when="" claude="" unhooked=""
  dark=""; agents=""; odd=""
  case "${CLAUDE_CODE_SESSION_ID:+claude:}${v_agents:-}" in *claude:*) claude=1 ;; esac   # Claude's settings file helps a Claude session and no other
  while IFS= read -r sha; do
    [ -n "$sha" ] || continue
    c="$(_kit_agent_ids_in "$repo" "$sha" claude)"; g="$(_kit_agent_ids_in "$repo" "$sha" git)"
    [ -n "$c" ] && claude=1 || bare=1
    [ -n "$g" ] || unhooked=1
    case "$g" in *claude:*) claude=1 ;; esac
    case $'\n'"$g"$'\n' in
      $'\n\n'|*" session=unstable"$'\n'*) dark="${dark}${dark:+ }${sha:0:9}" ;;
      *) key=""; case $'\n'"$(_kit_agent_git_bodies "$repo" "$sha")" in *$'\n'key=*) key=1 ;; esac
         while IFS= read -r i; do
           case "$(_kit_agent_kind "$i")" in
             process) proc=1 ;;
             kit) kit=1; [ -n "$key" ] || kit0=1 ;;
             own) [ -n "$own" ] || own="${sha:0:9}"; [ -n "$key" ] || own0="${own0}${own0:+ }${sha:0:9}" ;;
           esac
         done <<< "$g" ;;
    esac
  done <<< "$shas"
  if [ -n "$kit0" ] && [ -n "$own0" ]; then cross=1; dark="${dark}${dark:+ }$own0"; odd=", or named another way than the rest with no process beside it"; fi
  [ -n "$bare" ] || { dark=""; agents=1; }
  hat="${KIT_HAT_FILE_REL:-the hat file, whose path scripts/lib/hat-file.sh defines and which failed to load here (restore it: git checkout \$(git log -1 --format=%h --diff-filter=d -- scripts/lib/hat-file.sh) -- scripts/lib/hat-file.sh)}"
  if [ -n "$role" ]; then land="then land it from there, with the $role hat declared (\"$role $id\" in $hat)"; else land="then re-run the command that refused"; fi
  if [ -n "$agents" ] && [ -n "$shas" ]; then
    who="a dispatched QA agent, or a fresh session, with the $(_kit_agent_hooks_of "$repo") hooks on,"
    [ -z "$role" ] || land="$land; a dispatched agent's lands by re-running the command that refused"
  elif [ -n "$dark" ] || [ -z "$shas" ]; then
    who="a fresh session, or a terminal in this clone, that made none of these commits${cross:+ (not one the same editor or server process runs)}"
  elif [ -n "$own" ] && { [ -n "$own0" ] || [ -z "$proc$kit" ]; }; then
    cross="$proc$kit"
    who="a fresh session of the agent whose session id code commit ${own0%% *} carries (a tool started inside it can carry the same id), with KIT_SESSION_ID unset, as it was for that commit${cross:+ (not one the same editor or server process runs)},"
    [ -n "$own0" ] || who="a fresh session of the agent whose session id code commit $own carries (a tool started inside it can carry the same id), with KIT_SESSION_ID unset, as it was for that commit, or, once it has run ten minutes, a terminal in this clone that made none of these commits (not one the same editor or server process runs),"
  else
    cross="$proc$own"
    who="a fresh session, or a terminal in this clone, that made none of these commits${cross:+ (not one the same editor or server process runs)}${kit:+, with a KIT_SESSION_ID of its own,}"
  fi
  young="in a session's first ten minutes"
  [ -z "$cross" ] || when=" once it has run ten minutes,"
  if ! _kit_agent_ps -o pid= -p "$$" >/dev/null 2>&1; then young="where ps is refused, as it is here"; [ -z "$when" ] || when=" once it has run ten minutes where ps answers (here it is refused),"; fi
  [ -z "$dark" ] || when=""
  [ -z "$dark" ] || land="$land; the landing will then need --unchecked \"<reason>\", because git has no usable record of code commit $dark"
  route="have $who re-walk the AC on the branch and${when:+,$when} commit a changed ## QA Verdict table on the trunk, $land"
  if [ -n "$leg" ] && [ -z "$agents$dark" ]; then route="have a dispatched QA agent, from the session that committed this verdict, re-walk the AC on the branch and commit a changed ## QA Verdict table on the trunk, then re-run the command that refused; or $route"; fi
  already="where a session or agent that wrote none of this code made the review now on the card, land it with that as the reason: ./scripts/finish-pr.sh $id --unchecked \"<reason>\" (a slice: ./scripts/subtask.sh move $id qa_complete --unchecked \"<reason>\"); the reason is written into the squash body and the card's Activity line"
  later="have the harness export KIT_SESSION_ID per session and KIT_AGENT_ID per dispatched agent from each session's start, before the code (set now, it does not make this session a second one)"
  [ -z "$claude" ] || later="wire the Claude hooks (in your own terminal, at the project root, run ./scripts/agent-setup.sh claude, then restart the session) so dispatched legs are told apart, or $later"
  # kit-route: ./setup.sh --kit-only => the operator's act, named so on this line
  [ -z "$unhooked" ] || [ -z "$dark" ] || later="run ./setup.sh --kit-only (it sets core.hooksPath; the operator's act: file it through ./scripts/ask.sh and carry on), so that git records every commit; then $later"
  later="for the cards after this one, $later"
}

# _kit_agent_unrunnable <repo> <why> <cause> <unchecked reason> — the check could not run. Prints the UNRUNNABLE line, then either returns 0 (the override, or the self-test's lenient seam) or refuses
# agent-check-unrunnable. Its Next is _kit_agent_route's, over the caller's shas, id and role, and <cause> adds what explains the state: unrecorded (the verdict has no record: the hooks are or are not wired here), unstable,
# no-verdict, no-code, ambiguous, or untold (git cannot say whether one session made both, or which agent of it). A code commit nobody can read comes before any cause. The lenient seam is honoured only behind a test-stub guard the
# production landing path refuses, as the gate command's is; nothing else turns this into a pass.
_kit_agent_unrunnable() {
  local repo="$1" why="$2" cause="$3" unchecked="$4" next="" wired=""
  KIT_AGENT_CHECK_UNCHECKED_USED=""; KIT_AGENT_CHECK_UNCHECKED_REASON=""
  echo "AGENT_CHECK: UNRUNNABLE — $why"
  if [ -n "$unchecked" ]; then KIT_AGENT_CHECK_UNCHECKED_USED=1; KIT_AGENT_CHECK_UNCHECKED_REASON="$unchecked"; echo "AGENT_CHECK: UNCHECKED — $unchecked"; return 0; fi
  # THE SELF-TEST'S SEAM, never the production route (that is --unchecked). It is honoured only where the landing is already marked a stub: the stub variable beside the stub gate command, which production refuses
  # for the landing and the mover alike; and it is not silent: it writes the UNCHECKED line and the reason into the squash body and the Activity line, so a landing it let through cannot read as checked.
  if [ "${KIT_AGENT_CHECK_LENIENT:-}" = 1 ] && { { [ "${FINISH_PR_TEST_ALLOW_STUB:-}" = 1 ] && [ -n "${FINISH_PR_PREMERGE_CMD:-}${FINISH_PR_VERIFY_CMD:-}" ]; } || { [ "${MOVE_ISSUE_TEST_ALLOW_STUB:-}" = 1 ] && [ -n "${MOVE_ISSUE_GATE_CMD:-}" ]; }; }; then
    KIT_AGENT_CHECK_UNCHECKED_USED=1; KIT_AGENT_CHECK_UNCHECKED_REASON="the self-test's lenient seam (nothing was checked)"
    echo "AGENT_CHECK: UNCHECKED — $KIT_AGENT_CHECK_UNCHECKED_REASON"; return 0
  fi
  if _kit_agent_hooks_wired "$repo"; then wired=1; fi
  _kit_agent_route "$repo" "$shas" "$id" "$role"
  next="Next: $route; or, $already."   # on a line of its own: the census of Next lines reads no assignment inside a case arm
  case "${dark:+dark:}$cause" in
    no-code) next="Next: commit and push the card's code on its branch and have QA walk the AC on it, or name the branch that holds it (--branch <name>), then re-run the command that refused." ;;
    dark:no-verdict) next="Next: $route." ;;
    dark:*) next="Next: code commit $dark has no usable record (made before the hooks were wired, outside a recorded call, or $young$odd), and no new verdict changes that: $already. Otherwise $route." ;;
    no-verdict) next="Next: $route." ;;
    ambiguous) next="Next: $route, with no other agent's call running while it commits; or, $already." ;;
    unstable) next="Next: a commit named no session (made $young, or by a per-call launcher, with no session variable set): $route; or, $already." ;;
    unrecorded)
      if [ -n "$wired" ] && [ -z "$(_kit_agent_ids_in "$repo" "$verdict" claude)" ]; then next="Next: the hooks are wired here, so the verdict was committed outside a recorded call (by $KIT_AGENT_UNSEEN). Start the fresh session in the project's folder: $route; or, $already."
      # kit-route: ./setup.sh --kit-only => the operator's act, named so in this Next:
      else next="Next: run ./setup.sh --kit-only (it sets core.hooksPath in the shared .git/config; the operator's act: file it through ./scripts/ask.sh and carry on), so that a commit is recorded, then $route; or, $already."; fi ;;
  esac
  case "$cause" in no-code|ambiguous) ;; *) [ -n "$wired" ] || next="$next And $later." ;; esac
  kit_refuse 1 agent-check-unrunnable \
    "Error: AGENT_CHECK: UNRUNNABLE — $why (agent-check-unrunnable)" \
    "       The same-agent check could not run, and a landing it cannot judge is refused (process/contracts/agent-record.md)." \
    "$next" \
    "       NOTHING WAS CHANGED."
}

kit_agent_landing_check() {
  local repo="$1" trunk="$2" id="$3" branch="$4" root="${5:-progress}" hat="${6:-}" role="${7:-}" unchecked="${8:-}"
  local c verdict="" new old v_agents code_agents="" a sha n_code=0 tip shas ns ok vi ci ns_used="" v_used="" unstable_seen=0
  local bare="" no_claude="" same="" hit="" hit_ids="" wired="" ev_shas="" ev_lead="" ev_alt="" ev_p ev_paths vc vg near="" redo="" untold="" cross="" hit_sha="" dark="" agents="" who="" land="" route="" already="" later="" young="" odd=""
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
  n_code=0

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
  if [ -z "$verdict" ]; then
    _kit_agent_unrunnable "$repo" "no commit on $trunk wrote ${id}'s ## QA Verdict section, so there is no verdict commit to attribute." no-verdict "$unchecked"
    return 0
  fi
  v_agents="$(kit_agent_of "$repo" "$verdict")"
  case "$(printf '%s' "$v_agents" | LC_ALL=C awk 'END { print NR }')" in
    0) _kit_agent_unrunnable "$repo" "the QA verdict commit ${verdict:0:9} has no identity record (written outside the harness hooks, or the hooks are not wired)." unrecorded "$unchecked"; return 0 ;;
    1) case "$v_agents" in *"session=unstable") _kit_agent_unrunnable "$repo" "the QA verdict commit ${verdict:0:9} came from a process lineage that could not be told from a one-call intermediate, so it is not attributable." unstable "$unchecked"; return 0 ;; esac ;;
    *) _kit_agent_unrunnable "$repo" "the QA verdict commit ${verdict:0:9} is claimed by more than one identity ($(printf '%s' "$v_agents" | tr '\n' ';')), so it is not attributable." ambiguous "$unchecked"; return 0 ;;
  esac

  # THE SEAT'S OWN VERDICT UNDER ANOTHER HAT. The reviewer's table written and landed by the thread that is not wearing the reviewer's hat is the
  # separation held in name only; a dispatched leg's verdict commit is recorded to the leg, so it never reaches this arm.
  if [ -n "$hat" ] && [ -n "$role" ] && [ "$(printf '%s' "$hat" | tr 'A-Z' 'a-z')" != "$(printf '%s' "$role" | tr 'A-Z' 'a-z')" ]; then
    case "$v_agents" in
      "agent=main session="*)
        _kit_agent_route "$repo" "$shas" "$id" "$role"
        a=""; [ -z "$dark" ] || a=" (either landing needs --unchecked \"<reason>\": git has no usable record of code commit $dark)"
        kit_refuse 1 qa-verdict-seat-hat \
          "Error: ${id}'s QA verdict (commit ${verdict:0:9}) was committed by a session's own thread, this one or another ($v_agents), and this session's declared hat is '$hat', not '$role'." \
          "       A verdict the seat wrote itself and then landed is the checker being the author under another name." \
          "Next: if THIS session is the reviewing one, declare the $role hat first (write \"$role $id\" to ${KIT_HAT_FILE_REL:-the hat file, whose path scripts/lib/hat-file.sh defines and which failed to load here (restore it: git checkout \$(git log -1 --format=%h --diff-filter=d -- scripts/lib/hat-file.sh) -- scripts/lib/hat-file.sh)}, before the next change) and run the landing again; a verdict a separate $role session wrote is landed by that $role session$a. Otherwise the review is still owed: $route." \
          "       NOTHING WAS CHANGED." ;;
    esac
  fi

  # THE COMPARISON IS WITHIN ONE RECORD NAMESPACE. A commit has a Claude record (the harness hooks saw the call) or a git record (the post-commit and post-merge hooks saw the commit), and a call the hooks miss
  # leaves one with only the second. An identity of one namespace is never compared with another's, which can never match, so the two are read in turn and never ORed:
  #   1. a match in the Claude namespace on any one code commit refuses, whatever the others lack: it names the agent that made that commit, and moving on to the git record would drop it;
  #   2. else, where the verdict commit has a single Claude record and every code commit has one or more, that namespace decides, and no match is clean;
  #   3. else the git namespace is read on the same terms. It names a session, not a leg: another session is clean, and a match refuses only where no commit here has a Claude record. Where one has, two legs of
  #      that session may be in play, so the match is UNRUNNABLE: a refusal would call two agents one with no way past it, and a pass would let one session's verdict and code through in silence.
  #      Where the verdict commit has a Claude record, a code commit with one of its own is no match here: 1 has already told its author from the reviewer;
  #      There two commits that name their session in two ways (KIT_SESSION_ID, an agent's own variable, a process) are compared by process (_kit_agent_ids_for): one is a match, two are clean, and one git cannot tell goes to 4 where no other commit is a match;
  #   4. else the check is UNRUNNABLE. A git record that says `unstable` is no identity.
  # A CODE COMMIT CLAIMED BY SEVERAL IDENTITIES (two calls running when it appeared) is read as its set of claimants, never as unrecorded: its author is one of them, so a verdict by an identity outside the
  # set is not the author's, and one inside it is refused. Only a commit with NO identity in a namespace sends the check to the next one: a doubly claimed commit alone does not.
  # An ambiguous VERDICT commit was refused above (UNRUNNABLE, ambiguous): it has no one identity to look for.
  if [ -z "$shas" ]; then
    _kit_agent_unrunnable "$repo" "the branch (tip $tip) has no commit of its own beyond $trunk, so the verdict's ($v_agents) has no code commit to be compared with." no-code "$unchecked"
    return 0
  fi
  for ns in claude git; do
    ok=1; ci=""
    vi="$(_kit_agent_ids_in "$repo" "$verdict" "$ns")"
    case "$(printf '%s' "$vi" | LC_ALL=C awk 'END { print NR }')" in
      1) case "$vi" in *"session=unstable") unstable_seen=1; ok=0 ;; esac ;;
      *) ok=0 ;;
    esac
    if [ "$ok" -eq 1 ]; then
      while IFS= read -r sha; do
        [ -n "$sha" ] || continue
        n_code=$((n_code + 1))
        a="$(_kit_agent_ids_for "$repo" "$sha" "$ns" "$verdict")"
        [ "$ns" != claude ] || case $'\n'"$a"$'\n' in *$'\n'"$vi"$'\n'*) same="$vi" ;; esac
        if [ -z "$a" ]; then
          ok=0
          # A commit with no record in EITHER namespace (made where no hook ran) is named in the UNRUNNABLE reason: it is the one to look at.
          [ -n "$bare" ] || [ -n "$(_kit_agent_ids_in "$repo" "$sha" "$([ "$ns" = claude ] && echo git || echo claude)")" ] || bare="${sha:0:9}"
        else
          case $'\n'"$a"$'\n' in *" session=unstable"$'\n'*) unstable_seen=1; ok=0 ;; *$'\n'"untold "*) [ -n "$untold" ] || untold="${sha:0:9}"$'\n'"$a" ;; *) ci="${ci}${a}"$'\n' ;; esac
        fi
      done <<< "$shas"
    fi
    # A commit git cannot tell from the verdict's session leaves nothing to conclude, except where another one is certainly that session's: that is a refusal, whatever else is on the branch.
    if [ -n "$untold" ]; then case $'\n'"$ci" in *$'\n'"$vi"$'\n'*) ;; *) ok=0 ;; esac; fi
    if [ -n "$same" ]; then ok=1; ci="$same"$'\n'; fi
    if [ "$ok" -eq 1 ]; then ns_used="$ns"; v_used="$vi"; code_agents="$ci"; break; fi
  done
  if [ -z "$ns_used" ] && [ -n "$untold" ] && [ "$unstable_seen" -eq 0 ] && [ -z "$bare" ]; then
    a="${untold#*$'\n'}"; a="${a%%$'\n'*}"
    _kit_agent_unrunnable "$repo" "of the QA verdict commit ${verdict:0:9} ($vi) and code commit ${untold%%$'\n'*} ($a) $([ "$a" = "$vi" ] && echo "both carry one session's name" || echo "each names its session another way (KIT_SESSION_ID, the agent's own variable, or its process)"), and ${untold##*untold }, so git cannot tell whether one session made both." untold "$unchecked"
    return 0
  fi
  if [ -z "$ns_used" ]; then
    _kit_agent_unrunnable "$repo" "the verdict commit ${verdict:0:9} and every code commit on the branch (tip $tip) are not all recorded in one record namespace$([ "$unstable_seen" -eq 0 ] || printf ' (a lineage that could not be told from a one-call intermediate is no identity)')$([ -z "$bare" ] || printf '; code commit %s has no record at all' "$bare"), so the verdict's ($v_agents) has nothing to be compared with." "$([ "$unstable_seen" -eq 0 ] && echo unrecorded || echo unstable)" "$unchecked"
    return 0
  fi
  case $'\n'"$code_agents" in *$'\n'"$v_used"$'\n'*)
    # What each commit's records can tell, for rule 3 and for the route a refusal prints. near: a commit with no Claude record that git may read as the verdict's session; no_claude: those the harness recorded no agent for.
    vc="$(_kit_agent_ids_in "$repo" "$verdict" claude)"; vg="$(_kit_agent_ids_in "$repo" "$verdict" git)"
    case "$vg" in *$'\n'*|*"session=unstable") vg="" ;; esac
    ci="$vc"; [ -n "$vc" ] || no_claude="${verdict:0:9}"
    while IFS= read -r sha; do
      a="$(_kit_agent_ids_for "$repo" "$sha" git "$verdict")"
      if [ -n "$(_kit_agent_ids_in "$repo" "$sha" claude)" ]; then ci=1; continue; fi
      no_claude="${no_claude}${no_claude:+ }${sha:0:9}"
      case $'\n'"$a"$'\n' in *$'\n'"$vg"$'\n'*|*$'\n'"untold "*) near=1 ;; *) [ -n "$vg" ] || near=1 ;; esac
    done <<< "$shas"
    if [ "$ns_used" = git ]; then
      [ -z "$vc" ] || [ -n "$near" ] || return 0
      if [ -n "$ci" ]; then
        _kit_agent_unrunnable "$repo" "the QA verdict commit ${verdict:0:9} and code on the branch (tip $tip) came from one session, as git recorded it ($v_used), and git cannot tell two agents of a session apart; the harness recorded an agent for some of these commits and none for: $no_claude." untold "$unchecked"
        return 0
      fi
    fi
    _kit_agent_route "$repo" "$shas" "$id" "$role" "$([ "$ns_used" = git ] || [ -n "$near" ] || echo 1)"
    if [ "$ns_used" = claude ] && [ -n "$near$dark" ]; then
      # An agent dispatched from this session would pass rule 1 and meet rule 3 or 4, a second refusal after a whole re-review, so the route offers none.
      redo="$route. Not an agent dispatched from this session: the harness recorded no agent for $no_claude, so git's record is read, and that agent shares this session's."
    fi
    # The first code commit the verdict's identity claimed, and everyone who claimed it; and every other one it claimed (hits), so a re-walk
    # that answers the first is not refused again on the next.
    local hits="" nh=0
    while IFS= read -r sha; do
      [ -n "$sha" ] || continue
      a="$(_kit_agent_ids_for "$repo" "$sha" "$ns_used" "$verdict")"
      case $'\n'"$a"$'\n' in *$'\n'"$v_used"$'\n'*)
        nh=$((nh + 1)); hits="${hits}${hits:+, }${sha:0:9}"
        [ -n "$hit" ] || { hit="${sha:0:9}"; hit_sha="$sha"; hit_ids="$a"; } ;;
      esac
    done <<< "$shas"
    # Of unlike kinds, one process made both: the identity the commit is recorded under is not the verdict's, and no second call claimed it.
    if [ "$ns_used" = git ]; then
      a="$(_kit_agent_ids_in "$repo" "$hit_sha" git)"
      case $'\n'"$a"$'\n' in *$'\n'"$v_used"$'\n'*) ;; *) cross=" ($hit is recorded as $(printf '%s' "$a" | tr '\n' ';'), by the same process: a variable set for one of the two and not for the other does not make them two sessions)"; hit_ids="$v_used" ;; esac
    fi
    # EVIDENCE ONLY. When every branch commit the verdict's identity claimed touches only dev/evidence/<id>/, the likely cause is QA's own
    # evidence committed on the work branch, and the Next names it and its trunk route. Only the Next changes: those commits are still counted
    # (a Dev evidence-only commit by the verdict's identity is authorship too). A merge lists no paths here, so it is never evidence only.
    while IFS= read -r sha; do
      [ -n "$sha" ] || continue
      a="$(_kit_agent_ids_for "$repo" "$sha" "$ns_used" "$verdict")"
      case $'\n'"$a"$'\n' in *$'\n'"$v_used"$'\n'*) : ;; *) continue ;; esac
      ev_paths="$(git -C "$repo" -c core.quotePath=off diff-tree --no-commit-id --name-only -r "$sha" 2>/dev/null)"
      [ -n "$ev_paths" ] || { ev_shas=""; break; }
      while IFS= read -r ev_p; do
        case "$ev_p" in "dev/evidence/$id/"?*) : ;; *) ev_paths="" ;; esac
      done <<< "$ev_paths"
      [ -n "$ev_paths" ] || { ev_shas=""; break; }
      ev_shas="${ev_shas}${ev_shas:+ }${sha:0:9}"
    done <<< "$shas"
    if [ -n "$ev_shas" ]; then
      ev_lead="every branch commit by $v_used ($ev_shas) touches only dev/evidence/${id}/, so the likely cause is QA's own evidence committed on the work branch, which makes QA an author there: QA's evidence, cited or not, goes on the trunk with ./scripts/register-commit.sh --role QA, never on the work branch. So: "
      ev_alt="       Or drop those commits instead (the operator's act: file it through ./scripts/ask.sh and carry on): commit those files on the trunk with ./scripts/register-commit.sh --role QA, have the branch's Dev remove those commits and push the branch with --force-with-lease (QA does not rewrite a branch it reviewed), then re-run the command that refused."
    fi
    if [ "$(printf '%s' "$hit_ids" | LC_ALL=C awk 'END { print NR }')" -gt 1 ]; then
      local -a mc=("Error: ${id}'s QA verdict (commit ${verdict:0:9}) was committed by $v_used, one of the identities that claimed code commit $hit on the branch (tip $tip): $(printf '%s' "$hit_ids" | tr '\n' ';')."
        "       Two calls were running when that commit was made, so each claimed it, and its author is one of them; a verdict by any of them may be the author's. The checker must not be the author.")
      [ "$nh" -le 1 ] || mc+=("       $v_used claimed $nh code commits on the branch in all: $hits; the agent that re-walks must have run during none of them.")
      kit_refuse 1 qa-verdict-same-agent "${mc[@]}" \
        "Next: ${ev_lead}${redo:-$route.} Its calls must not have run while ${hits} $([ "$nh" -le 1 ] && echo was || echo were) made. --unchecked does not waive this refusal." \
        ${ev_alt:+"$ev_alt"} \
        "       NOTHING WAS CHANGED."
    fi
    if [ "$ns_used" = git ]; then
      wired="$later"
      if _kit_agent_hooks_wired "$repo"; then
        wired="the $(_kit_agent_hooks_of "$repo") hooks are wired here, but these commits carry no Claude record: $no_claude (made by $KIT_AGENT_UNSEEN). Start the fresh session in the project's folder"
      fi
      kit_refuse 1 qa-verdict-same-agent \
        "Error: ${id}'s QA verdict (commit ${verdict:0:9}) was committed by the same agent, in the same session, that committed code on the branch (tip $tip), as git recorded it: $v_used$cross." \
        "       The checker must not be the author. This is the git record, which sees a commit's session and cannot tell a dispatched leg from the session that dispatched it unless the harness names its legs." \
        "Next: ${ev_lead}$route. --unchecked does not waive this refusal. And $wired." \
        ${ev_alt:+"$ev_alt"} \
        "       NOTHING WAS CHANGED."
    fi
    kit_refuse 1 qa-verdict-same-agent \
      "Error: ${id}'s QA verdict (commit ${verdict:0:9}) was committed by the same agent, in the same session, that committed code on the branch (tip $tip): $v_used." \
      "       The checker must not be the author." \
      "Next: ${ev_lead}${redo:-$route.} --unchecked does not waive this refusal." \
      "      Re-committing this table under the same agent and session changes nothing (the check reads the NEWEST commit that changed that section); if no other agent is available, stop and hand off." \
      ${ev_alt:+"$ev_alt"} \
      "       NOTHING WAS CHANGED." ;;
  esac
  return 0
}
