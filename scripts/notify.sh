#!/usr/bin/env bash
# KIT-CLASS: KIT — transport-agnostic notifier; a no-op unless a backend is set. See process/EXTRACTION.md.
# KIT-DISPOSITION: DELETE-IF-UNUSED — remove it, or record keeping it on purpose in process/LOCAL-PROCEDURES.md.
# Outbound notifications — the INTERACTION LAYER (transport-agnostic).
#
# This is the stable API every caller uses. It gates by notification class,
# requires a session slug, builds a normalized message, and dispatches to the
# ONE backend selected by NOTIFY_BACKEND. Swapping chat apps = change
# NOTIFY_BACKEND + add an adapter under scripts/notify/<backend>.sh; callers
# never change.
#
# OFF BY DEFAULT. With NOTIFY_BACKEND unset every send is a silent no-op, so this
# whole subsystem is inert until a project configures it.
#
# Usage:
#   ./scripts/notify.sh <class> <message> --session <slug> [--ref X] [--progress k/N] [--warn-if-skipped]
#   ./scripts/notify.sh <class> --message <text> --session <slug> [...]   # the message once, either way
#   ./scripts/notify.sh test [--session <slug>]
#   Without --session a send is a no-op that exits 0 (SESSION SLUG, below): silent when the backend is
#   off or the class unrouted, else a one-line stderr warning. `test` is the exception.
#   --warn-if-skipped says NOT DELIVERED on stderr when nothing is sent because the backend is none or the
#   class is unrouted, where it would exit silently: a watchdog's finding (stall.sh --notify) must not vanish.
#
# Classes:  attention | blocked | done | milestone | progress
#   attention = needs your input (gate / permission / approval)
#   blocked   = stopped / escalation / error
#   done      = a run or major task finished
#   milestone = coarse progress (issue merged, branch landed)
#   progress  = fine-grained steps (step 3/99)
# Each class is routed by two environment lists:
#   NOTIFY_WITH_MSG_AND_ALERT = sent AND your phone buzzes (loud)
#   NOTIFY_WITH_MSG_ONLY      = sent silently — lands in the chat, no phone alert
#   in NEITHER list           = not sent at all   (in both → treated as alert)
#
# Config (the project's environment file): NOTIFY_BACKEND, NOTIFY_WITH_MSG_AND_ALERT,
#   NOTIFY_WITH_MSG_ONLY, NOTIFY_ON_SETUP_FAILURE, NOTIFY_PROJECT, + that backend's
#   credentials. The kit reads `.env` at the repo root because that is where a
#   project's secrets already live; that file is the PROJECT's to own and must never
#   be committed (state the variable in your own credential doc).
#   THE FILE IS READ AS DATA, NEVER SOURCED: one NAME=value per line (an `export ` prefix, one layer of
#   quotes and a trailing ` # comment` are understood; nothing is expanded or run). Only two groups of
#   names are taken: NOTIFY_*, then, once a backend other than none is chosen, that backend's own names,
#   which start with its name in capitals (TELEGRAM_BOT_TOKEN for telegram). Any other name in the file (a
#   database password, say) is never read, never reaches the adapter and cannot abort a send. A name in
#   the file wins over the same name in the environment.
#
# WHAT AN ADAPTER RECEIVES, in its environment: NOTIFY_TEXT (the whole line), NOTIFY_CLASS, NOTIFY_SESSION,
#   NOTIFY_REF, NOTIFY_SILENT (true = deliver without an alert), NOTIFY_PROJECT_RESOLVED, and its own names
#   above. The shipped adapter reads NOTIFY_TEXT, NOTIFY_SILENT and NOTIFY_PROJECT_RESOLVED; the others are
#   there for an adapter that routes by class, session or reference.
#
# Delivery is BEST-EFFORT: a failed send NEVER aborts the caller (exit 0), but
# prints a loud "⚠ delivery FAILED" so the calling agent can track it and tell
# the user. `test` is the exception — it exits non-zero on failure, which is the
# mechanism a caller branches on.
#
# NOTHING IN THE KIT BRANCHES ON NOTIFY_ON_SETUP_FAILURE: the knob declares the project's
# policy, `test`'s exit status carries the fact, and the caller acts on the pair.
#
# SESSION SLUG: pings fire only when given --session. The human-launched session
# holds its slug in context and passes it; subagents it spawns are NOT given one,
# so their calls no-op — the launching session is the single voice. Two
# concurrent human sessions each pass their own slug and stay distinguishable.

set -uo pipefail   # NOT -e: a failed send must not abort the caller

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")/.." && pwd)"
# Refusals go through the one helper: a `refusal=` record and a Next: line.
# shellcheck source=lib/refuse.sh
. "$ROOT/scripts/lib/refuse.sh"
# shellcheck source=lib/usage.sh
. "$ROOT/scripts/lib/usage.sh"

# Read the project's environment file as DATA (see "Config" above): every NAME=value line whose name
# matches the pattern given is exported, the last one wins, and no line is ever run or expanded.
_notify_env() {   # <regex for the names to take>
  local line name val re="^($1)\$"
  [ -f "$ROOT/.env" ] || return 0
  while IFS= read -r line || [ -n "$line" ]; do
    line="${line#"${line%%[![:space:]]*}"}"
    case "$line" in ''|'#'*) continue ;; esac
    case "$line" in 'export'[[:space:]]*) line="${line#export}"; line="${line#"${line%%[![:space:]]*}"}" ;; esac
    name="${line%%=*}"
    [ "$name" != "$line" ] || continue
    name="${name%"${name##*[![:space:]]}"}"
    [[ "$name" =~ $re ]] || continue
    val="${line#*=}"
    val="${val#"${val%%[![:space:]]*}"}"
    case "$val" in
      '"'*) val="${val#\"}"; val="${val%%\"*}" ;;
      "'"*) val="${val#\'}"; val="${val%%\'*}" ;;
      *) val="${val%%[[:space:]]#*}"; val="${val%"${val##*[![:space:]]}"}" ;;
    esac
    export "$name=$val"
  done < "$ROOT/.env"
  return 0
}
_notify_env 'NOTIFY_[A-Za-z0-9_]*'

NOTIFY_BACKEND="${NOTIFY_BACKEND:-none}"
NOTIFY_WITH_MSG_AND_ALERT="${NOTIFY_WITH_MSG_AND_ALERT:-attention,blocked,done}"
NOTIFY_WITH_MSG_ONLY="${NOTIFY_WITH_MSG_ONLY:-milestone}"
NOTIFY_WITH_MSG_AND_ALERT="${NOTIFY_WITH_MSG_AND_ALERT// /}"   # tolerate "a, b"
NOTIFY_WITH_MSG_ONLY="${NOTIFY_WITH_MSG_ONLY// /}"
NOTIFY_ON_SETUP_FAILURE="${NOTIFY_ON_SETUP_FAILURE:-continue}"

if [ -n "${NOTIFY_PROJECT:-}" ]; then
  PROJECT="$NOTIFY_PROJECT"
else
  PROJECT="$(basename "$(git -C "$ROOT" rev-parse --show-toplevel 2>/dev/null || echo "$ROOT")")"
fi

warn() { printf 'notify: %s\n' "$*" >&2; }
usage() { kit_usage "${BASH_SOURCE[0]}"; }   # the header above: one text, no hand-kept copy
# A usage request always succeeds, in any position (issue-creation.md § 3).
for _a in "$@"; do case "$_a" in -h|--help) usage; exit 0 ;; esac; done

CMD="${1:-}"
[ -z "$CMD" ] && { usage >&2; exit 2; }
shift || true

case "$CMD" in
  test) MODE=test ;;
  attention|blocked|done|milestone|progress) MODE=send; CLASS="$CMD" ;;
  *) warn "unknown class/command '$CMD' (use: attention|blocked|done|milestone|progress|test)"; exit 2 ;;   # exit-class: usage
esac

MESSAGE=""; SESSION=""; REF=""; PROGRESS=""; WARN_SKIP=0
# A LEADING '-' IS NEVER A POSITIONAL MESSAGE (issue-creation.md § 3): a forgotten message must not
# send the next flag as its body. Text that starts with '-' travels as --message <text>.
_has_msg=0; for _a in "$@"; do [ "$_a" != --message ] || _has_msg=1; done
if [ "$MODE" = "send" ]; then
  case "${1:-}" in
    -?*) if [ "$_has_msg" = 0 ]; then
           echo "Error: '$1' is not a message — a leading '-' is never a positional value." >&2
           echo "       To send text that starts with '-', pass it as  --message <text>." >&2
           exit 2   # exit-class: usage
         fi ;;
    *) MESSAGE="${1:-}"; shift || true ;;
  esac
fi
# need_val — refuse an option whose value is missing: exit 2, naming it (issue-creation.md § 3).
need_val() {
  [ "$#" -ge 2 ] || { echo "Error: $1 requires a value." >&2; exit 2; }
}

while [ $# -gt 0 ]; do
  case "$1" in
    --session) need_val "$@"; SESSION="$2"; shift 2 ;;
    --ref) need_val "$@"; REF="$2"; shift 2 ;;
    --progress) need_val "$@"; PROGRESS="$2"; shift 2 ;;
    --warn-if-skipped) WARN_SKIP=1; shift ;;
    --message) need_val "$@"
               [ -z "$MESSAGE" ] || { echo "Error: the message is given twice. Give it once, positionally or as --message." >&2; exit 2; }   # exit-class: usage
               MESSAGE="$2"; shift 2 ;;
    # An illegal invocation refuses with 2; the fail-soft exit 0 is for a failed DELIVERY only.
    -*) echo "Error: unknown option: $1" >&2; exit 2 ;;   # exit-class: usage
    *) echo "Error: unknown argument: $1" >&2; exit 2 ;;   # exit-class: usage
  esac
done

ADAPTER="$ROOT/scripts/notify/${NOTIFY_BACKEND}.sh"

# Backend disabled — the single-app latch default.
if [ "$NOTIFY_BACKEND" = "none" ]; then
  if [ "$MODE" = "test" ]; then
    echo "notify: disabled (NOTIFY_BACKEND=none). Notifications are optional — set NOTIFY_BACKEND in your environment file to enable."
  elif [ "$WARN_SKIP" = 1 ]; then
    warn "NOT DELIVERED — NOTIFY_BACKEND is none, so nothing was sent. Set NOTIFY_BACKEND in your environment file for this to reach anyone."
  fi
  exit 0   # silent no-op for sends
fi

# stall.sh, the watchdog beside the adapters, is not one: run as a backend it would dump its usage. Compared
# without case, because a case-folding volume finds stall.sh under Stall and STALL as well.
_is_stall=false
[ "$(printf '%s' "$NOTIFY_BACKEND" | tr 'A-Z' 'a-z')" != stall ] || _is_stall=true
# A backend is a file name under scripts/notify/: a name holding a '/' or '..' would reach a script elsewhere.
_bad_name=false
case "$NOTIFY_BACKEND" in */*|*..*) _bad_name=true ;; esac
if [ ! -f "$ADAPTER" ] || [ "$_is_stall" = true ] || [ "$_bad_name" = true ]; then
  avail="$( { ls "$ROOT"/scripts/notify/*.sh 2>/dev/null || true; } | sed 's|.*/||; s/\.sh$//' | grep -vx stall | paste -sd, -)"
  _na_what="no adapter for NOTIFY_BACKEND='$NOTIFY_BACKEND' (expected scripts/notify/${NOTIFY_BACKEND}.sh). Available: ${avail:-none}"
  [ "$_is_stall" = false ] || _na_what="NOTIFY_BACKEND='$NOTIFY_BACKEND' names the stall watchdog (scripts/notify/stall.sh), which is not an adapter. Available: ${avail:-none}"
  [ "$_bad_name" = false ] || _na_what="NOTIFY_BACKEND='$NOTIFY_BACKEND' is not a backend name: it holds a '/' or '..', and a backend is a file name under scripts/notify/. Available: ${avail:-none}"
  [ "$MODE" != "test" ] || kit_refuse 1 notify-no-adapter \
    "notify: $_na_what" \
    "Next: set NOTIFY_BACKEND in your environment file to an available backend (or none)$([ "$_is_stall" = true ] || [ "$_bad_name" = true ] || printf ', or add scripts/notify/%s.sh' "$NOTIFY_BACKEND")."
  warn "$_na_what"
  exit 0
fi

# The backend's own names, now that one is chosen: those that start with its name in capitals (see "Config").
_notify_pfx="$(printf '%s' "$NOTIFY_BACKEND" | tr 'a-z' 'A-Z' | tr -c 'A-Z0-9' '_')"
_notify_env "${_notify_pfx}_[A-Za-z0-9_]*"

export NOTIFY_PROJECT_RESOLVED="$PROJECT"
export NOTIFY_SESSION="$SESSION"
export NOTIFY_REF="$REF"   # for an adapter that routes by reference; the shipped one does not read it

if [ "$MODE" = "test" ]; then
  if bash "$ADAPTER" test; then
    echo "notify: ✅ test OK via '$NOTIFY_BACKEND' (project=$PROJECT)"
    exit 0
  else
    rc=$?
    # The policy vocabulary is `continue|abort`, as .env.example spells it.
    warn "❌ test FAILED via '$NOTIFY_BACKEND' (see DIAGNOSIS above). Policy NOTIFY_ON_SETUP_FAILURE=$NOTIFY_ON_SETUP_FAILURE — abort: halt + tell the user; continue: warn + proceed. Nothing here enforces it; the caller acts on this exit status."
    exit "$rc"   # exit-class: internal
  fi
fi

# --- send ---
# Class routing — alert (loud) wins over msg-only (silent); absent from both → not sent.
case ",$NOTIFY_WITH_MSG_AND_ALERT," in
  *",$CLASS,"*) NOTIFY_SILENT="false" ;;
  *)
    case ",$NOTIFY_WITH_MSG_ONLY," in
      *",$CLASS,"*) NOTIFY_SILENT="true" ;;
      *) [ "$WARN_SKIP" = 0 ] || warn "NOT DELIVERED — class '$CLASS' is in neither NOTIFY_WITH_MSG_AND_ALERT nor NOTIFY_WITH_MSG_ONLY, so it is not sent."
         exit 0 ;;   # in neither list — silent no-op (not sent)
    esac
    ;;
esac
export NOTIFY_SILENT

# Session required (the subagent guard).
if [ -z "$SESSION" ]; then
  warn "[$CLASS] skipped: no --session slug. Pings fire only from the human-launched session, not subagents."
  exit 0
fi

case "$CLASS" in
  attention) TAG="🔔 attention" ;;
  blocked)   TAG="⛔ blocked" ;;
  done)      TAG="✅ done" ;;
  milestone) TAG="📦 milestone" ;;
  progress)  TAG="⏳ progress" ;;
esac

PREFIX="[$PROJECT · $SESSION]"
[ -n "$PROGRESS" ] && PREFIX="$PREFIX [$PROGRESS]"
[ -n "$REF" ] && MESSAGE="$REF: $MESSAGE"

export NOTIFY_TEXT="$PREFIX $TAG — $MESSAGE"
export NOTIFY_CLASS="$CLASS"

if bash "$ADAPTER" send; then
  exit 0
else
  warn "⚠ delivery FAILED ($NOTIFY_BACKEND) for [$CLASS] — message NOT sent. The run continues; the agent should track this and tell the user. Diagnose with: ./scripts/notify.sh test"
  exit 0   # fail-soft: never abort the caller
fi
