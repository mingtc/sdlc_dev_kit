#!/usr/bin/env bash
# KIT-CLASS: KIT — writes one agent's wiring and its form, run by a person in their own terminal. See process/EXTRACTION.md, and process/contracts/agent-setup.md.
# agent-setup.sh — wire the kit's hooks for the agent this project runs under.
#
# Run it in your own terminal, at the project root. An agent cannot do this for itself: Claude Code refuses to write its
# own settings, and Codex keeps .codex and .git read-only.
#
# Usage:
#   ./scripts/agent-setup.sh <agent>           show what it will write, ask once, write it, say what you must still do
#   ./scripts/agent-setup.sh --yes <agent>     the same without the question
#   ./scripts/agent-setup.sh --print <agent>   show it and write nothing (an agent's session may run this)
#   ./scripts/agent-setup.sh --unattended <agent>  print the line that launches it with nobody watching; write nothing
#   ./scripts/agent-setup.sh --help
#
#   claude        .claude/settings.json
#   codex         .codex/hooks.json and .codex/config.toml (not tested with a live session)
#   antigravity   .agents/hooks.json (not tested with a live session)
#
# Each also gets process/AGENT.md, the form: short facts about the agent, which check-board.sh and the landing read to find
# the hook file. For any other name it writes the form with blanks for your agent to fill; run it again and it reads them.
#
# It writes inside the project only, and prints what belongs in your own settings. A file that exists and differs is yours:
# it is left as it is, and the part it lacks is printed for you to merge. A second run changes nothing.
#
# Exit codes:
#   0  done, or nothing to do, or you answered no; also where the output says NOT WIRED or NOT WRITTEN of a file
#   1  refused: run inside an agent's session, a file it could not write, or a part of the kit it needs is missing
#   2  usage error, or no answer could be read and --yes was not given; nothing was written
set -uo pipefail
unset CDPATH

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd -P)"
# shellcheck source=lib/usage.sh
. "$SCRIPT_DIR/lib/usage.sh"
# shellcheck source=lib/refuse.sh
. "$SCRIPT_DIR/lib/refuse.sh"
usage() { kit_usage "${BASH_SOURCE[0]}"; }
for _a in "$@"; do case "$_a" in -h|--help) usage; exit 0 ;; esac; done

YES=""; PRINT=""; UNATTENDED=""; AGENT=""
for _a in "$@"; do
  case "$_a" in
    --yes) YES=1 ;;
    --print) PRINT=1 ;;
    --unattended) UNATTENDED=1 ;;
    -*) echo "agent-setup.sh: unknown option '$_a'" >&2; usage >&2; exit 2 ;;
    *) [ -z "$AGENT" ] || { echo "agent-setup.sh: one agent at a time (got '$AGENT' and '$_a')." >&2; usage >&2; exit 2; }
       AGENT="$_a" ;;
  esac
done
case "$AGENT" in
  ''|*[!a-z0-9-]*|-*) echo "agent-setup.sh: name one agent, in lower-case letters, digits and '-' (got '$AGENT')." >&2; usage >&2; exit 2 ;;
esac

# shellcheck source=lib/agent-record.sh
. "$SCRIPT_DIR/lib/agent-record.sh" 2>/dev/null; . "$SCRIPT_DIR/lib/agent-form.sh" 2>/dev/null
if [ -z "${KIT_AGENT_TABLE:-}" ] || ! command -v kit_aform_put >/dev/null 2>&1 || [ ! -f "$ROOT/$KIT_AFORM_TEMPLATE" ]; then
  kit_refuse 1 agent-setup-kit-file-missing \
    "Error: scripts/lib/agent-record.sh, scripts/lib/agent-form.sh or process/templates/AGENT.template.md is missing, so nothing can be written." \
    "Next: for f in scripts/lib/agent-record.sh scripts/lib/agent-form.sh process/templates/AGENT.template.md; do git checkout \$(git log -1 --format=%h --diff-filter=AM -- \$f) -- \$f; done" \
    "       NOTHING WAS CHANGED."
fi

if [ -n "$UNATTENDED" ]; then
  . "$SCRIPT_DIR/lib/hook-json.sh" 2>/dev/null
  if ! OUT="$(kit_aform_unattended "$ROOT" "$AGENT")"; then
    OUT="${OUT:-.claude/settings.unattended.json.example}"
    # The project's own copy may never have been committed, and git would put back an older one over what it holds now.
    NEXT="Next: a person mends the JSON of $OUT and its deny list, or moves it out of .claude/ so that the shipped example is used, then runs this again."
    case "$OUT" in *.example) NEXT="Next: a person restores it, then runs this again: git checkout \$(git log -1 --format=%h --diff-filter=AM -- $OUT) -- $OUT" ;; esac
    kit_refuse 1 agent-setup-no-deny-list \
      "Error: $OUT is missing, or its deny list or launch line cannot be read, so nothing would hold a run that nobody watches." \
      "$NEXT" "       NOTHING WAS CHANGED."
  fi
  P=.claude/settings.unattended.json; [ -f "$ROOT/$P" ] || P="$P.example"
  T="$(kit_aform_trunk_open "$ROOT" "$ROOT/$P")"; TRC=$?
  # kit-route: git remote set-branches => the operator's act, named so in this Next:
  # kit-route: git remote set-head => the operator's act, named so in this Next:
  [ "$TRC" -ne 3 ] || kit_refuse 1 agent-setup-trunk-unknown \
    "Error: this project's trunk is not known: neither ${KWT_REMOTE:-origin}/HEAD nor kit-init.sh's line in scripts/config.sh names a branch the remote has, as last fetched here, so nobody can tell whether a deny rule of $P stops a push to it." \
    "Next: the operator's act, then run this again: git fetch ${KWT_REMOTE:-origin} +<your-trunk>:refs/remotes/${KWT_REMOTE:-origin}/<your-trunk> && git remote set-branches --add ${KWT_REMOTE:-origin} <your-trunk> && git remote set-head ${KWT_REMOTE:-origin} <your-trunk>" \
    "       Both settings it changes are the operator's act. NOTHING WAS CHANGED."
  # kit-route: git push *: => the operator's act, named so in this Next:
  [ -z "$T" ] || kit_refuse 1 agent-setup-trunk-not-denied \
    "Error: this project's trunk is $T, and no deny rule of $P names it, so a run that nobody watches could push straight to it (git push ${KWT_REMOTE:-origin} feature/x:$T)." \
    "Next: the operator's act: add the deny rule \"Bash(git push *:$T*)\" with the command below, at the project's root, commit .claude/settings.unattended.json, and run this again:" \
    "  sed 's|\"deny\": \[|&\"Bash(git push *:$T*)\",|' $P > .claude/profile.new && mv .claude/profile.new .claude/settings.unattended.json" \
    "       NOTHING WAS CHANGED."
  printf '%s\n' "$OUT"; exit 0
fi

if [ -z "$PRINT" ]; then
  IN="$(kit_aform_sessions)"
  [ -z "$IN" ] || kit_refuse 1 agent-setup-in-session \
    "Error: this is a session of ${IN%% *} (${IN#* } is set), and the wiring of an agent is a person's to write." \
    "Next: a person pastes this line in their own terminal, outside any agent: cd $(kit_sq "$ROOT") && ./scripts/agent-setup.sh $AGENT" \
    "       Your own terminal may have inherited the variable from an agent that opened it: open a new one, or unset it there first." \
    "       (a session with nobody watching files that with ./scripts/ask.sh and carries on). --print shows what it would write." \
    "       NOTHING WAS CHANGED."
fi

FORM="$ROOT/$KIT_AFORM_REL"
ODD="$(kit_aform_odd "$ROOT")"
[ -z "$ODD" ] || kit_refuse 1 agent-setup-form-unread \
  "Error: the hook file line of $KIT_AFORM_REL reads '$ODD', which is neither one path nor the word none, so nothing can read it." \
  "Next: write the project path of the hook file there and nothing after it, or none, then run this again." \
  "       NOTHING WAS CHANGED."
ODD="$(kit_aform_claims_odd "$FORM")"
[ -z "$ODD" ] || kit_refuse 1 agent-setup-claim-unknown \
  "Error: the hooks claimed line of $KIT_AFORM_REL holds $ODD, which is none of: $KIT_AFORM_CLAIMS. Nothing would check it." \
  "Next: $KIT_AFORM_CLAIMS_NEXT" \
  "       Then run this again. NOTHING WAS CHANGED."
WRITE=(); LEFT=(); BLOCKED=()
while IFS= read -r rel; do
  state="$(kit_aform_state "$ROOT" "$AGENT" "$rel")"
  case "$state" in
    absent)
      WRITE+=("$rel")
      printf '\n%s\n' "── $rel (new)"
      kit_aform_text "$ROOT" "$AGENT" "$rel" | sed 's/^/    /' ;;
    same)    echo "$rel: as the kit writes it, left alone" ;;
    wired)   echo "$rel: yours, and it names every hook command of the kit; left alone (under which event and tool each one stands was not compared)" ;;
    differs) LEFT+=("$rel") ;;
    blocked) BLOCKED+=("$rel") ;;
  esac
done <<< "$(kit_aform_files "$AGENT")"
[ -z "$PRINT" ] || [ ${#WRITE[@]} -gt 0 ] || echo "Nothing would be written."

if [ -z "$PRINT" ] && [ ${#WRITE[@]} -gt 0 ]; then
  if [ -z "$YES" ]; then
    printf '\nWrite %s in %s? [y/N] ' "${WRITE[*]}" "$ROOT"
    if ! IFS= read -r answer; then echo; echo "agent-setup.sh: no answer could be read. Run it in a terminal, or add --yes. Nothing was written." >&2; exit 2; fi   # exit-class: usage
    case "$answer" in [yY]|[yY][eE][sS]) ;; *) echo "Nothing was written."; exit 0 ;; esac
  fi
  echo
  for rel in "${WRITE[@]}"; do
    kit_aform_put "$ROOT" "$AGENT" "$rel" || kit_refuse 1 agent-setup-cannot-write \
      "Error: $rel could not be written in $ROOT." \
      "Next: make its folder writable for you, then run ./scripts/agent-setup.sh $AGENT again: it writes only what is missing."
    echo "wrote $rel"
  done
fi

for rel in ${BLOCKED[@]+"${BLOCKED[@]}"}; do
  printf '\n%s\n' "NOT WRITTEN: $rel, or a folder of it, is a link or is not what the name says, and this script writes only inside the project. Its text: ./scripts/agent-setup.sh --print $AGENT after you have replaced the link."
done
BLANKS="$(kit_aform_blanks "$FORM" | tr '\n' ',' | sed -e 's/,$//' -e 's/,/, /g')"
for rel in ${LEFT[@]+"${LEFT[@]}"}; do
  if [ "$rel" = "$KIT_AFORM_REL" ]; then
    was="$(kit_aform_other "$ROOT" "$AGENT")"
    if [ -z "$was" ]; then echo "$rel: yours, left alone"; [ -z "$BLANKS" ] || ! kit_aform_known "$AGENT" || echo "$rel still has blanks: $BLANKS"; else printf '\n%s\n' "$was"; fi
    continue
  fi
  printf '\n%s\n' "NOT WIRED: $rel is yours and was left alone. It lacks:"
  kit_aform_missing "$ROOT" "$AGENT" "$rel" | sed 's/^/    /'
  echo "Merge that from the kit's own text of it, which is:"
  kit_aform_text "$ROOT" "$AGENT" "$rel" | sed 's/^/    /'
done

if ! kit_aform_known "$AGENT" && [ -f "$FORM" ] && [ "$(kit_aform_get "$FORM" agent)" = "$AGENT" ]; then
  # An agent the kit holds no files for: the form is all there is, so say what it lacks and whether what it names is there.
  if [ -z "$BLANKS" ]; then
    raw="$(kit_aform_get "$FORM" "hook file")"
    if [ "$raw" = none ]; then echo "The form says $AGENT has no hook file: what git records at a commit is all there is."
    elif ! kit_aform_inside "$raw"; then echo "The form's hook file is outside the project ($raw), so nothing reads it. Name one inside it, or none."
    elif kit_aform_wired "$ROOT"; then kit_aform_row "$AGENT"; echo "For the calls it can read, $raw runs the kit's hooks."
    else echo "NOT WIRED: $raw is absent, or runs none of scripts/hooks/."; fi
    exit 0
  fi
  echo "$KIT_AFORM_REL still has blanks: $BLANKS"
fi
printf '\nWhat you must still do:\n'
for rel in ${LEFT[@]+"${LEFT[@]}"} ${BLOCKED[@]+"${BLOCKED[@]}"}; do
  [ "$rel" = "$KIT_AFORM_REL" ] || echo "  First do what is printed above for $rel: until then not all of it is wired."
done
kit_aform_after "$ROOT" "$AGENT" | sed 's/^/  /'
echo "  Then have a session of $AGENT run ./scripts/agent-check.sh: it shows whether the hooks hold that agent, and writes the result in the form."
[ -n "$PRINT" ] || [ ${#WRITE[@]} -eq 0 ] || echo "  Then commit and push ${WRITE[*]}: check-board.sh reads the trunk, and says hooks: off until the hook file is there."
