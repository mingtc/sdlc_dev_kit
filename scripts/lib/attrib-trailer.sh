#!/usr/bin/env bash
# KIT-CLASS: KIT — the generated-attribution wording family, one authoring site.
# See process/EXTRACTION.md.
#
# WHY THIS EXISTS: scripts/githooks/commit-msg's rule (2) refuses the attribution-trailer family
# (doctrine/commit-hygiene.md § A.1) at write time; check-board.sh arm [h] reads history for the
# same family. Two readers of one rule drift, so there is one: kit_attrib_offender below is what
# the hook and arm [h] both call, and the wording list and tool markers it reads are authored once,
# in the hook. The same holds for the subjects git and the host write, which rule (1) does not
# apply to: kit_subject_exemption below is the one list, and the hook and arm [e] both call it.
#
# kit_attrib_trailer_words <repo-root>
#   Echoes the hook's declared `ATTRIB_TRAILER_WORDS` value (the `<word>-by` alternation, no
#   trailing colon), or nothing if it cannot be read. Callers must treat empty as "could not
#   read", never as "no wordings declared" — mirrors lib/role-set.sh's kit_role_set.
kit_attrib_trailer_words() {
  sed -n "s/^ATTRIB_TRAILER_WORDS='\(.*\)'/\1/p" "$1/scripts/githooks/commit-msg" 2>/dev/null | head -1
}

# kit_tool_name_words <repo-root>
#   Echoes the hook's declared `TOOL_NAME_WORDS` value (the words a tool's display name carries beside its marker),
#   or nothing if it cannot be read; the hook refuses to run rule (2) on an empty or differing read, as for the wordings.
kit_tool_name_words() {
  sed -n "s/^TOOL_NAME_WORDS='\(.*\)'/\1/p" "$1/scripts/githooks/commit-msg" 2>/dev/null | head -1
}

# kit_normalize_hyphens — filter, stdin to stdout: every Unicode hyphen/dash a person's editor or
# a harness's own banner commonly substitutes for `-` (U+2010 hyphen, U+2011 non-breaking hyphen,
# U+2012 figure dash, U+2013 en dash, U+2014 em dash, U+2015 horizontal bar, U+2212 minus sign) is
# folded to the plain ASCII hyphen BEFORE either reader matches. Run this first, always: a pattern
# anchored on `-by:` does not see `\xe2\x80\x91by:` and reads a refused wording as clean.
kit_normalize_hyphens() {
  sed \
    -e "s/$(printf '\xe2\x80\x90')/-/g" \
    -e "s/$(printf '\xe2\x80\x91')/-/g" \
    -e "s/$(printf '\xe2\x80\x92')/-/g" \
    -e "s/$(printf '\xe2\x80\x93')/-/g" \
    -e "s/$(printf '\xe2\x80\x94')/-/g" \
    -e "s/$(printf '\xe2\x80\x95')/-/g" \
    -e "s/$(printf '\xe2\x88\x92')/-/g"
}

# kit_subject_exemption <subject>
#   THE ONE LIST of the subjects git and the host write, which the role-tag rule does not apply to.
#   Echoes the class and returns 0: `merge` (git quotes the branch, the tag, the remote-tracking ref and the
#   commit: `Merge branch '…'`, `Merge remote-tracking branch '…'`, `Merge tag '…'`, `Merge commit '…'`; a hosted
#   merge names its number: `Merge pull request #<n> …`), `revert` (`Revert "…"`, `Revert '…'`, and `Reapply "…"`, git's revert of a revert) or `fixup` (the
#   autosquash markers `fixup! `, `squash! `, `amend! `). Returns 1 for every other subject. Without the quote or
#   the number a glob also matches an ordinary subject a person wrote ("Merge commit messages into one doc"), which git
#   never generated. git's squash template ("Squashed commit of the following:") is NOT listed: it is the prefill of
#   a commit somebody is making by hand, and that commit takes a role tag like any other. The class is the caller's
#   to use: the hook accepts all three on the subject alone, and check-board.sh arm [e] still checks a revert's and a
#   fixup's diff before it lets one go.
kit_subject_exemption() {
  case "$1" in
    "Merge branch '"*|"Merge remote-tracking branch '"*|"Merge tag '"*|"Merge commit '"*) printf 'merge\n'; return 0 ;;
    "Merge pull request #"[0-9]*) printf 'merge\n'; return 0 ;;
    "Revert \""*|"Revert '"*|"Reapply \""*) printf 'revert\n'; return 0 ;;
    "fixup! "*|"squash! "*|"amend! "*) printf 'fixup\n'; return 0 ;;
  esac
  return 1   # return-class: predicate
}

# _kit_trailer_names_a_tool <trailer-line> <markers> <name-words>
#   True when the trailer line is the TOOL's: its name part (the text after the colon, before any `<`) is a tool's
#   name and nothing else, or its address is a no-reply address at a vendor's own domain. Never a substring of a
#   person's name: `Claude Monet`, `Bot-Smith`, `ClaudeBot` and `Jane Doe <jane@openai.com>` are people.
#   A tool's name is made of marker words, version numbers (`4.5`, `v2`) and the words a display name carries
#   beside its marker (the hook's TOOL_NAME_WORDS: `code`, `assist`, `chat`, `cli`, …), with at least one marker
#   among them; a parenthetical is dropped first. With <name-words> empty (the hook declares none) the rest of the name does not
#   matter: one marker word makes it a tool's. A vendor domain is one whose dot-separated
#   label is exactly a marker (`anthropic.com`, not `gemini-labs.io`).
_kit_trailer_names_a_tool() {
  local rest name addr lp dom tok seen=0 ok=1 label
  local -a toks labels
  rest="${1#*:}"
  name="${rest%%<*}"; addr=""
  case "$rest" in *"<"*) addr="${rest#*<}"; addr="${addr%%>*}" ;; esac
  name="$(printf '%s' "$name" | tr '[:upper:]' '[:lower:]')"; addr="$(printf '%s' "$addr" | tr '[:upper:]' '[:lower:]')"
  # A `[bot]` login is a machine account, and no person holds one: a name or an address that carries it is a tool's.
  case "$name$addr" in *'[bot]'*) return 0 ;; esac
  # The name is split into words on anything that is not a letter, a digit or a dot (`claude-code`, `Claude,`, `claude:opus`
  # and an emoji beside a name each split), after a parenthetical is dropped.
  name="$(printf '%s' "$name" | sed -e 's/([^)]*)//g' | tr -c 'a-z0-9.' ' ')"
  toks=(); IFS=' ' read -r -a toks <<< "$name"
  if [ "${#toks[@]}" -gt 0 ]; then
    for tok in "${toks[@]}"; do
      case "$tok" in
        [0-9]*|v[0-9]*) ;;
        *) if printf '%s\n' "$tok" | grep -xE "$2" >/dev/null; then seen=1
           elif [ -n "$3" ] && ! printf '%s\n' "$tok" | grep -xE "$3" >/dev/null; then ok=0; fi ;;
      esac
    done
    if [ "$ok" -eq 1 ] && [ "$seen" -eq 1 ]; then return 0; fi
  fi
  if [ -n "$addr" ]; then
    lp="${addr%@*}"; dom="${addr#*@}"
    case "$lp" in
      noreply|no-reply|no_reply|donotreply|do-not-reply) ;;
      *) return 1 ;;   # return-class: predicate
    esac
    labels=(); IFS=. read -r -a labels <<< "$dom"
    if [ "${#labels[@]}" -gt 0 ]; then
      for label in "${labels[@]}"; do
        if printf '%s\n' "$label" | grep -xE "$2" >/dev/null; then return 0; fi
      done
    fi
  fi
  return 1   # return-class: predicate
}

# kit_attrib_offender <repo-root> <message-text-on-stdin>
#   Echoes the first line of stdin that carries a generated-attribution line, normalized (Unicode
#   hyphens folded), or nothing if none does. Three arms, each anchored at a line start behind
#   optional whitespace, a list bullet and a backtick: (a) a `<word>-by:` trailer that is a tool's own
#   (_kit_trailer_names_a_tool), (b) "generated (with|by) …" prose naming a tool or carrying a link (a banner), (c) "written (with|by) …"
#   prose naming a tool. The wording list and the markers are the ones the hook declares. Returns 1 for no
#   match AND when either declaration cannot be read: a caller that must not accept on an unreadable
#   declaration checks kit_attrib_trailer_words first.
kit_attrib_offender() {
  local root="$1" words markers names body found line
  words="$(kit_attrib_trailer_words "$root")"; names="$(kit_tool_name_words "$root")"
  markers="$(sed -n "s/^TOOL_TRAILER_MARKERS='\(.*\)'/\1/p" "$root/scripts/githooks/commit-msg" 2>/dev/null | head -1)"
  # `names` may be empty: a hook older than the declaration has no TOOL_NAME_WORDS line, and an upgrade can put this reader beside it.
  # With no words to read, a name holding a marker is a tool's whatever its other words are (see _kit_trailer_names_a_tool), so the
  # rule stays on, and strict: it refuses `Claude Monet` too, which is a refusal, never a silent accept.
  [ -n "$words" ] && [ -n "$markers" ] || return 1   # return-class: predicate
  body="$(cat | kit_normalize_hyphens)"
  found=""
  while IFS= read -r line; do
    if _kit_trailer_names_a_tool "$line" "$markers" "$names"; then found="$line"; break; fi
  done < <(printf '%s\n' "$body" | grep -iE "^[[:space:]]*([-*][[:space:]]+)?\`?(${words})[[:space:]]*:")
  [ -n "$found" ] || found="$(printf '%s\n' "$body" \
      | grep -iE "^[[:space:]]*([-*][[:space:]]+)?\`?[^[:alnum:]]*generated[[:space:]-]+(with|by)[[:space:]:](.*[^[:alnum:]])?(${markers})([^[:alnum:]]|\$)" \
      | sed -n '1p')"
  # …or a BANNER: "Generated with [Some Tool](https://…)" carries a link even when the tool's name is no marker.
  [ -n "$found" ] || found="$(printf '%s\n' "$body" \
      | grep -iE '^[[:space:]]*([-*][[:space:]]+)?`?[^[:alnum:]]*generated[[:space:]-]+(with|by)[[:space:]:].*\[[^]]*\]\(' \
      | sed -n '1p')"
  [ -n "$found" ] || found="$(printf '%s\n' "$body" \
      | grep -iE "^[[:space:]]*([-*][[:space:]]+)?\`?[^[:alnum:]]*written[[:space:]-]+(with|by)(.*[^[:alnum:]])?(${markers})([^[:alnum:]]|\$)" \
      | sed -n '1p')"
  [ -n "$found" ] || return 1   # return-class: predicate
  printf '%s\n' "$found"
  return 0
}
