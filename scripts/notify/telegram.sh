#!/usr/bin/env bash
# KIT-CLASS: KIT — one notify backend; add siblings the same way. See process/EXTRACTION.md.
# KIT-DISPOSITION: DELETE-IF-UNUSED — remove it, or record keeping it on purpose in process/LOCAL-PROCEDURES.md.
# telegram.sh — Telegram transport adapter for scripts/notify.sh, the COMMUNICATION-METHOD LAYER.
#
# It knows nothing about issue ids, gates or progress — it just delivers a
# normalized message. Swappable: any other chat adapter implements the same verbs
# and the interaction layer is unchanged. This one ships because it is the
# cheapest end-to-end example (a bot token and a chat id, no app to register).
#
# Verbs:
#   send    — deliver NOTIFY_TEXT (exported by notify.sh). Exit 0 ok, non-0 + reason.
#   test    — diagnose config + connectivity end-to-end (token → chat → delivery).
#   chatid  — setup helper: print your chat id from the bot's recent messages. Needs jq.
#
# EVERY FAILURE PATH NAMES ITS FIX. That is the copyable part of this adapter, not
# the vendor: a notification backend that fails with "send failed" teaches the
# operator nothing, so each branch below prints a DIAGNOSIS and the next action.
#
# Reads from the environment (exported by notify.sh, or, when run standalone, the first two read
# from the project's environment file as DATA, never sourced):
#   TELEGRAM_BOT_TOKEN, TELEGRAM_CHAT_ID, NOTIFY_TEXT, NOTIFY_PROJECT_RESOLVED.
#
# THE BOT TOKEN IS NEVER AN ARGUMENT TO curl: it is part of the URL, and a program's arguments are
# visible to every local user for as long as it runs. The URL goes to curl on its standard input.

set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
# Refusals go through the one helper: a `refusal=` record and a Next: line.
# shellcheck source=../lib/refuse.sh
. "$SCRIPT_DIR/../lib/refuse.sh"

# Standalone setup commands (chatid/test run by hand) need credentials. The file is read as DATA, as notify.sh
# reads it (one NAME=value line, one layer of quotes, a trailing ` # comment`): never sourced, so another name in
# it can neither abort this script nor run, and only these two names are taken.
_env_get() {   # NAME — the last NAME=value line of .env, or nothing
  local v
  v="$(sed -n "s/^[[:space:]]*\(export[[:space:]][[:space:]]*\)\{0,1\}$1[[:space:]]*=[[:space:]]*//p" "$ROOT/.env" 2>/dev/null | tail -n 1)"
  case "$v" in
    '"'*) v="${v#\"}"; v="${v%%\"*}" ;;
    "'"*) v="${v#\'}"; v="${v%%\'*}" ;;
    *) v="${v%%[[:space:]]#*}"; v="${v%"${v##*[![:space:]]}"}" ;;
  esac
  printf '%s' "$v"
}
if [ -f "$ROOT/.env" ]; then
  [ -n "${TELEGRAM_BOT_TOKEN:-}" ] || TELEGRAM_BOT_TOKEN="$(_env_get TELEGRAM_BOT_TOKEN)"
  [ -n "${TELEGRAM_CHAT_ID:-}" ] || TELEGRAM_CHAT_ID="$(_env_get TELEGRAM_CHAT_ID)"
fi

API="https://api.telegram.org/bot${TELEGRAM_BOT_TOKEN:-}"
err() { printf 'telegram: %s\n' "$*" >&2; }

# POST helper → echoes "BODY\nHTTPCODE"; returns non-0 only on transport failure. The URL, which holds the token,
# is a config line on curl's stdin, not an argument.
tg_post() {
  local method="$1"; shift
  printf 'url = "%s/%s"\n' "$API" "$method" | curl -sS -m 10 -w '\n%{http_code}' -X POST --config - "$@" 2>/dev/null
}
tg_get() {
  printf 'url = "%s/%s"\n' "$API" "$1" | curl -sS -m 10 -w '\n%{http_code}' --config - 2>/dev/null
}
code_of() { printf '%s' "$1" | tail -n1; }
body_of() { printf '%s' "$1" | sed '$d'; }

VERB="${1:-send}"

# A usage request is answered before the verb is interpreted, in any position
# (issue-creation.md § 3).
for _a in "$@"; do case "$_a" in -h|--help) VERB="$_a" ;; esac; done
case "${VERB:-}" in
  -h|--help|help)
    # Loaded here only: sending does not depend on the help renderer.
    # shellcheck source=../lib/usage.sh
    . "$SCRIPT_DIR/../lib/usage.sh" || exit 1   # exit-class: internal
    kit_usage "${BASH_SOURCE[0]:-$0}"; exit 0 ;;
esac

case "$VERB" in
  send)
    if [ -z "${TELEGRAM_BOT_TOKEN:-}" ] || [ -z "${TELEGRAM_CHAT_ID:-}" ]; then
      kit_refuse 1 telegram-credentials-missing \
        "telegram: missing TELEGRAM_BOT_TOKEN or TELEGRAM_CHAT_ID in the environment file" \
        "Next: set both in the environment file, then run  ./scripts/notify.sh test  to check them."
    fi
    # NOTIFY_SILENT=true → the message is delivered with no sound/vibration (it
    # still lands in the chat). Set by notify.sh from NOTIFY_WITH_MSG_ONLY.
    resp="$(tg_post sendMessage \
      --data-urlencode "chat_id=${TELEGRAM_CHAT_ID}" \
      --data-urlencode "text=${NOTIFY_TEXT:-(no message)}" \
      --data "disable_notification=${NOTIFY_SILENT:-false}" \
      --data "disable_web_page_preview=true")" || { err "network error reaching the API host"; exit 1; }   # exit-class: internal
    [ "$(code_of "$resp")" = "200" ] && exit 0
    err "send failed (HTTP $(code_of "$resp")): $(body_of "$resp" | tr -d '\n' | cut -c1-200)"
    exit 1   # exit-class: internal
    ;;

  test)
    # 1) token present?
    if [ -z "${TELEGRAM_BOT_TOKEN:-}" ]; then
      kit_refuse 1 telegram-token-empty \
        "telegram: DIAGNOSIS: TELEGRAM_BOT_TOKEN is empty." \
        "Next: create a bot with the platform's bot-registration flow and paste its token into your environment file."
    fi
    # 2) token valid + reachable?
    resp="$(tg_get getMe)" || { err "DIAGNOSIS: cannot reach the API host (network / DNS / proxy / firewall). → Check connectivity."; exit 1; }   # exit-class: internal
    code="$(code_of "$resp")"; body="$(body_of "$resp")"
    if [ -z "$code" ]; then err "DIAGNOSIS: no response from the API host (network). → Check connectivity."; exit 1; fi   # exit-class: internal
    if [ "$code" = "401" ]; then
      kit_refuse 1 telegram-token-invalid \
        "telegram: DIAGNOSIS: invalid bot token (401 Unauthorized)." \
        "Next: re-copy the token into TELEGRAM_BOT_TOKEN."
    fi
    if [ "$code" != "200" ]; then err "DIAGNOSIS: getMe failed (HTTP $code): $(printf '%s' "$body" | tr -d '\n' | cut -c1-160)"; exit 1; fi   # exit-class: internal
    botname="$(printf '%s' "$body" | jq -r '.result.username // "?"' 2>/dev/null || echo '?')"
    # 3) chat id present?
    if [ -z "${TELEGRAM_CHAT_ID:-}" ]; then
      kit_refuse 1 telegram-chat-id-empty \
        "telegram: DIAGNOSIS: token OK (bot @$botname) but TELEGRAM_CHAT_ID is empty." \
        "Next: message your bot once, then run: ./scripts/notify/telegram.sh chatid"
    fi
    # 4) end-to-end delivery
    proj="${NOTIFY_PROJECT_RESOLVED:-$(basename "$ROOT")}"
    resp="$(tg_post sendMessage \
      --data-urlencode "chat_id=${TELEGRAM_CHAT_ID}" \
      --data-urlencode "text=✅ notify test OK — [$proj] via @$botname")" || { err "DIAGNOSIS: network error during sendMessage."; exit 1; }   # exit-class: internal
    code="$(code_of "$resp")"; body="$(body_of "$resp")"
    if [ "$code" = "200" ]; then echo "telegram: test message delivered to chat ${TELEGRAM_CHAT_ID} (bot @$botname)"; exit 0; fi
    if grep -qi -- 'chat not found' <<< "$body"; then
      kit_refuse 1 telegram-chat-id-wrong \
        "telegram: DIAGNOSIS: TELEGRAM_CHAT_ID='${TELEGRAM_CHAT_ID}' is wrong, or you haven't messaged the bot yet." \
        "Next: send your bot any message, then re-fetch via: ./scripts/notify/telegram.sh chatid"
    fi
    err "DIAGNOSIS: sendMessage failed (HTTP $code): $(printf '%s' "$body" | tr -d '\n' | cut -c1-200)"
    exit 1   # exit-class: internal
    ;;

  chatid)
    if ! command -v jq >/dev/null 2>&1; then
      kit_refuse 1 telegram-jq-missing \
        "telegram: chatid needs jq to read the bot's reply, and jq is not on PATH." \
        "Next: install jq, then run this again; or read the id from the bot's getUpdates reply (result[].message.chat.id) and set TELEGRAM_CHAT_ID yourself."
    fi
    if [ -z "${TELEGRAM_BOT_TOKEN:-}" ]; then
      kit_refuse 1 telegram-token-empty \
        "telegram: TELEGRAM_BOT_TOKEN is empty." \
        "Next: set TELEGRAM_BOT_TOKEN in your environment file first."
    fi
    resp="$(tg_get getUpdates)" || { err "cannot reach the API host."; exit 1; }   # exit-class: internal
    [ "$(code_of "$resp")" = "200" ] || { err "getUpdates failed (HTTP $(code_of "$resp")). Check the bot token."; exit 1; }   # exit-class: internal
    id="$(body_of "$resp" | jq -r '[.result[].message.chat.id] | last // empty' 2>/dev/null)"
    if [ -z "$id" ]; then
      kit_refuse 1 telegram-no-recent-messages \
        "telegram: no recent messages found. (getUpdates only sees the last ~24h and won't work if a webhook is set.)" \
        "Next: open the app, send your bot any message (e.g. \"hi\"), then run this again."
    fi
    echo "Your TELEGRAM_CHAT_ID is: $id"
    echo "Paste it into your environment file →  TELEGRAM_CHAT_ID=\"$id\""
    ;;

  *) err "unknown verb '$VERB' (send|test|chatid)"; exit 2 ;;   # exit-class: usage
esac
