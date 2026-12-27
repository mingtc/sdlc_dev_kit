#!/usr/bin/env bash
# KIT-CLASS: KIT — the one-time migration for a project that kit-init.sh stamped: show, by the project's own manifest row, that a file differs from what the old kit shipped by nothing but the stamps. See process/EXTRACTION.md.
#
# WHAT IT IS FOR. Older kit-init.sh runs wrote the project's issue prefix, trunk and role set into kit-owned
# files (the role documents, the card templates, scripts/config.sh and, with --roles, the scripts that carried the role set), so every
# later upgrade of those files was a hand merge with no base. kit-init.sh no longer does that. A project that
# was stamped before still holds stamped copies; kit-upgrade.sh sources this file and, for each such file,
# asks one question: reverse the stamps, and is the result byte-equal to the project's OWN old manifest row?
#   yes -> the file is the old shipped copy plus the stamps and nothing else, so the upgrade may put the new
#          kit's copy there (the project's values live in scripts/config.sh and process/ROLES, not in it);
#   no  -> it is not touched, and the upgrade names it as a merge item with the reason.
# A wrong reverse can only produce a refusal, never a wrong replacement: the manifest row is the judge.
#
# IT STAYS, though nothing is stamped any more: this is planned as the last release whose tools are shell, and a
# project stamped before can still upgrade to it.
#
# CONTRACT. Everything is read as text; nothing is written except the files the caller names as outputs.
# No git, no network. bash 3.2, sed, awk, and a sha256 tool (shasum or sha256sum).
#   kit_us_init <project-root> <new-kit-root>   sets KUS_STATE and the KUS_* values; status 0 only when ready
#   kit_us_member <path>                        status 0 when <path> is a file a stamp could have touched
#   kit_us_prove <path> <old-row-hash> <out>    reverses the project's <path> into <out>; status 0 only when
#                                               the reverse hashes to <old-row-hash>
# KUS_STATE is ready, no-manifest, no-receipt, bad-receipt or no-sha: the caller's merge reasons key on it.

KUS_MARKER_KEYS='KIT-CLASS: KIT-DISPOSITION: KIT-MODULES: KIT-FEEDBACK'
KUS_RECEIPT='# Stamped by scripts/kit-init.sh'

kit_us_sha() {  # <file> — its sha256, or nothing without a tool
  if command -v shasum >/dev/null 2>&1; then shasum -a 256 "$1" 2>/dev/null | awk '{print $1}'
  elif command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" 2>/dev/null | awk '{print $1}'
  fi
}

# kit_us_lit <value> — <value> as an ERE that matches only itself, inside s@…@…@.
kit_us_lit() { printf '%s' "$1" | sed -e 's/[]$.*(){}+?|[@]/[&]/g' -e 's/[\\^]/\\&/g'; }

# _kit_us_decl <name> <file> — the default of NAME="${NAME:-<default>}" in <file>.
_kit_us_decl() { sed -n "s/^$1=\"\${$1:-\([^}]*\)}\"/\1/p" "$2" 2>/dev/null | head -1; }

kit_us_init() {
  KUS_TGT="$1"; KUS_SRC="$2"; KUS_STATE=ready; KUS_MAN="$1/process/KIT-MANIFEST"
  KUS_PFX=""; KUS_TRUNK=""; KUS_OLD_TRUNK=""; KUS_OLD_ROLES=""; KUS_PROJ_ROLES=""
  [ -f "$KUS_MAN" ] || { KUS_STATE=no-manifest; return 1; }   # return-class: predicate
  [ -n "$(kit_us_sha "$KUS_MAN")" ] || { KUS_STATE=no-sha; return 1; }   # return-class: predicate
  local cfg="$KUS_TGT/scripts/config.sh" receipt
  receipt="$(grep -F "$KUS_RECEIPT" "$cfg" 2>/dev/null | tail -1)"
  [ -n "$receipt" ] || { KUS_STATE=no-receipt; return 1; }   # return-class: predicate
  KUS_PFX="$(printf '%s' "$receipt" | sed -n 's/.*prefix \([^ ,]*\), trunk .*/\1/p')"
  KUS_TRUNK="$(printf '%s' "$receipt" | sed -n 's/.*prefix [^ ,]*, trunk \([^ ]*\) (kit-init.sh.*/\1/p')"
  [ -n "$KUS_PFX" ] && [ -n "$KUS_TRUNK" ] || { KUS_STATE=bad-receipt; return 1; }   # return-class: predicate
  KUS_OLD_TRUNK="$(sed -n 's/^KWT_TRUNK_LAST_RESORT="\${KWT_TRUNK_LAST_RESORT:-\([^}]*\)}"/\1/p' "$KUS_SRC/scripts/lib/kanban-worktree.sh" 2>/dev/null | head -1)"
  # The role-set read is the kit's one expression (scripts/lib/role-set.sh). FALLBACK POLICY HERE: empty, and an
  # unreadable set makes no role-set script a member (kit_us_member), so none is touched.
  KUS_OLD_ROLES="$(sed -n "s/^ROLE_PREFIXES='\(.*\)'/\1/p" "$KUS_SRC/scripts/githooks/commit-msg" 2>/dev/null | head -1)"
  KUS_PROJ_ROLES="$(sed -n "s/^ROLE_PREFIXES='\(.*\)'/\1/p" "$KUS_TGT/scripts/githooks/commit-msg" 2>/dev/null | head -1)"
  [ -n "$KUS_OLD_TRUNK" ] || { KUS_STATE=bad-receipt; return 1; }   # return-class: predicate
  KUS_TRUNK_LIT="$(kit_us_lit "$KUS_TRUNK")"
  return 0
}

# kit_us_member <path> — a file the stamp could have touched. The role-set scripts count only when the
# project's role set is not the kit's and the file carries it.
kit_us_member() {
  case "$1" in
    .claude/roles/*.md|.claude/templates/*.md|scripts/config.sh) return 0 ;;   # return-class: predicate
    scripts/*.sh|scripts/githooks/*)
      case "$1" in */*/*/*) return 1 ;; esac   # return-class: predicate
      [ -n "$KUS_PROJ_ROLES" ] && [ "$KUS_PROJ_ROLES" != "$KUS_OLD_ROLES" ] && [ -f "$KUS_TGT/$1" ] \
        && grep -qF -- "$KUS_PROJ_ROLES" "$KUS_TGT/$1" 2>/dev/null   # return-class: predicate
      return ;;   # return-class: predicate
  esac
  return 1   # return-class: predicate
}

_kit_us_hide() {
  local a=() k
  for k in $KUS_MARKER_KEYS; do a+=(-e "s|$k|@@KM$(printf '%s' "$k" | tr -cd 'A-Za-z0-9')@@|g"); done
  sed -E "${a[@]}"
}
_kit_us_restore() {
  local a=() k
  for k in $KUS_MARKER_KEYS; do a+=(-e "s|@@KM$(printf '%s' "$k" | tr -cd 'A-Za-z0-9')@@|$k|g"); done
  sed -E "${a[@]}"
}

# _kit_us_trunk <role|tpl> <keep|rev> <the new kit's copy of the file> — the trunk half of the reversal, a filter. The old stamp wrote
# the trunk in exactly two ways: the word the kit shipped as its trunk (`main`) in a role document, and the blank `<trunk>` in a
# template (templates also took the word). A word that merely EQUALS this project's trunk (`dev`, `trunk`, `release`) was never
# stamped, so no blanket replacement can tell them apart. The new kit's copy of the file tells them apart line by line: a line
# the new kit has too is left as it is; a line that is the new kit's line with the stamp applied goes back to it; any other line
# is the kit's changed text, and `keep` leaves it while `rev` reverses every whole word on it. The caller proves the result by
# its hash, so a wrong guess costs a refusal and never a wrong file.
# LIMIT: a line the new kit REWROTE that holds both the shipped trunk word and a word equal to the project's trunk (a trunk named `trunk`,
# against a line that says "the trunk branch (default `main`)") has no counterpart to guide it, and neither reading rebuilds the old file: the
# file is refused and named as a merge item, never rewritten.
# LIMIT: the project name, which the old stamp also wrote into the role documents wherever the shipped text held the blank, is not reversed here;
# the shipped documents of the releases this reverses carry no such blank, so a document that does is refused and named, never rewritten.
_kit_us_trunk() {
  KT="$KUS_TRUNK" KO="$KUS_OLD_TRUNK" awk -v kind="$1" -v var="$2" -v nf="$3" '
    function isl(c) { return c != "" && index("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz", c) > 0 }
    function wrep(s, from, to,   out, i, n, b, a) {
      out = ""; n = length(from); prev = ""
      while ((i = index(s, from)) > 0) {
        b = (i == 1) ? prev : substr(s, i - 1, 1); a = substr(s, i + n, 1)
        if (!isl(b) && !isl(a)) { out = out substr(s, 1, i - 1) to; prev = substr(from, n, 1) }
        else { out = out substr(s, 1, i + n - 1); prev = substr(from, n, 1) }
        s = substr(s, i + n)
      }
      return out s
    }
    function lit(s, from, to,   out, i) {
      out = ""
      while ((i = index(s, from)) > 0) { out = out substr(s, 1, i - 1) to; s = substr(s, i + length(from)) }
      return out s
    }
    function stamped(l,   r) {
      r = l
      if (kind == "tpl") r = lit(r, "<trunk>", ENVIRON["KT"])
      if (ENVIRON["KT"] != ENVIRON["KO"]) r = wrep(r, ENVIRON["KO"], ENVIRON["KT"])
      return r
    }
    function back(l) { return (kind == "tpl") ? wrep(l, ENVIRON["KT"], "<trunk>") : wrep(l, ENVIRON["KT"], ENVIRON["KO"]) }
    BEGIN { while ((getline l < nf) > 0) { have[l] = 1; st = stamped(l); if (st != l && !(st in map)) map[st] = l } }
    { if ($0 in have) print
      else if ($0 in map) print map[$0]
      else if (var == "rev") print back($0)
      else print }'
}

# _kit_us_doc <file> <role|tpl> <keep|rev> <the new kit's copy> — the file as the old kit shipped it, at the anchors the stamp wrote:
# the prefix (every shipped <PREFIX> is followed by `-`), then the trunk (above). A role document is only touched when the project's
# trunk is not the shipped one; a template always is.
_kit_us_doc() {
  local f="$1" kind="$2"
  _kit_us_hide < "$f" \
    | sed -E -e "s/(^|[^A-Za-z0-9])${KUS_PFX}-/\1<PREFIX>-/g" -e "s/(^|[^A-Za-z0-9])${KUS_PFX}-/\1<PREFIX>-/g" \
    | _kit_us_restore \
    | { if [ "$kind" = tpl ] || [ "$KUS_TRUNK" != "$KUS_OLD_TRUNK" ]; then _kit_us_trunk "$kind" "$3" "$4"; else cat; fi; }
}

_kit_us_region() { awk -v n="$2" '$0 == n"=(" {p=1} p {print} p && $0 == ")" {exit}' "$1"; }

# _kit_us_config <file> — scripts/config.sh with every value the project filled put back to the shipped default,
# and kit-init's receipt line (and the blank line before it) removed. The defaults are read from the NEW kit's
# own declarations, which are the old kit's.
_kit_us_config() {
  local n="$KUS_SRC/scripts/config.sh"
  CI="$(grep -m1 '^ISSUE_PREFIX=' "$n")" CP="$(grep -m1 '^PRD_PREFIX=' "$n")" \
  CN="$(grep -m1 '^PROJECT_NAME=' "$n")" CQ="$(grep -m1 '^QA_COMPLETE_THRESHOLD=' "$n")" \
  CM="$(grep -m1 '^POST_MERGE_PREP=' "$n")" CC="$(_kit_us_region "$n" CODE_GLOBS)" \
  CT="$(_kit_us_region "$n" TEST_GLOBS)" awk -v mark="$KUS_RECEIPT" '
    skip { if ($0 == ")") skip = 0; next }
    /^ISSUE_PREFIX=/ { out[++n] = ENVIRON["CI"]; next }
    /^PRD_PREFIX=/ { out[++n] = ENVIRON["CP"]; next }
    /^PROJECT_NAME=/ { out[++n] = ENVIRON["CN"]; next }
    /^QA_COMPLETE_THRESHOLD=/ { out[++n] = ENVIRON["CQ"]; next }
    /^POST_MERGE_PREP=/ { out[++n] = ENVIRON["CM"]; next }
    /^CODE_GLOBS=\($/ { out[++n] = ENVIRON["CC"]; skip = 1; next }
    /^TEST_GLOBS=\($/ { out[++n] = ENVIRON["CT"]; skip = 1; next }
    { out[++n] = $0 }
    END { if (index(out[n], mark) == 1 && out[n-1] == "") n -= 2
      for (i = 1; i <= n; i++) print out[i] }' "$1"
}

# kit_us_prove <path> <old-row-hash> <out> — reverse the project's <path> into <out>; 0 only when it hashes to the row.
kit_us_prove() {
  local p="$1" oh="$2" out="$3" f="$KUS_TGT/$1"
  [ -f "$f" ] || return 1   # return-class: predicate
  case "$p" in
    scripts/config.sh)   _kit_us_config "$f" > "$out" ;;
    .claude/roles/*|.claude/templates/*)
      # Two readings of a line the new kit does not have; the hash decides which, if either, is the old kit's file.
      local kind=role v; case "$p" in .claude/templates/*) kind=tpl ;; esac
      for v in keep rev; do
        _kit_us_doc "$f" "$kind" "$v" "$KUS_SRC/$p" > "$out"
        [ -n "$oh" ] && [ "$(kit_us_sha "$out")" = "$oh" ] && return 0   # return-class: predicate
      done ;;
    *) sed -e "s@$(kit_us_lit "$KUS_PROJ_ROLES")@${KUS_OLD_ROLES}@g" "$f" > "$out" ;;
  esac
  [ -n "$oh" ] && [ "$(kit_us_sha "$out")" = "$oh" ]   # return-class: predicate
}

# kit_us_holds_stamp <path> <scratch file> — 0 when reversing the stamps changes the project's <path> at all, so the file carries a stamp; 1 when it
# reads the same reversed (a file the project edited that kit-init never stamped, or never stamped with a value that differs from the shipped one).
# A refusal to prove a file is for stamps only when the file has any: otherwise what differs is the project's own edit.
kit_us_holds_stamp() {
  local p="$1" f="$KUS_TGT/$1" kind=role
  [ -f "$f" ] || return 1   # return-class: predicate
  case "$p" in
    scripts/config.sh)   _kit_us_config "$f" > "$2" ;;
    .claude/roles/*|.claude/templates/*)
      case "$p" in .claude/templates/*) kind=tpl ;; esac
      _kit_us_doc "$f" "$kind" keep "$KUS_SRC/$p" > "$2" ;;
    *) sed -e "s@$(kit_us_lit "$KUS_PROJ_ROLES")@${KUS_OLD_ROLES}@g" "$f" > "$2" ;;
  esac
  ! cmp -s "$f" "$2"   # return-class: predicate
}

# kit_us_is_new_stub <the project's scripts/config.sh> <sha256 of the new kit's copy> <scratch file> — 0 only when the file is that copy with
# the project's own values and the receipt in it, which is what a run of this pass leaves; a stub the kit has changed since is not.
kit_us_is_new_stub() {
  [ -f "$1" ] && [ -n "$2" ] || return 1   # return-class: predicate
  _kit_us_config "$1" > "$3" 2>/dev/null && [ "$(kit_us_sha "$3")" = "$2" ]   # return-class: predicate
}

# kit_us_convert_config <out> — the project's scripts/config.sh as the NEW kit's frozen values stub, carrying the
# project's own value lines and regions copied byte for byte (the scalar declarations, the CODE_GLOBS and TEST_GLOBS
# regions with whatever comment lines sit inside them) and kit-init's receipt. The function text and the prose are not
# copied: they are the library's now. Status 1 when the new kit's stub is not there to build on.
kit_us_convert_config() {
  local n="$KUS_SRC/scripts/config.sh" f="$KUS_TGT/scripts/config.sh" receipt
  [ -f "$n" ] && [ -f "$KUS_SRC/scripts/lib/config-lib.sh" ] || return 1   # return-class: predicate
  receipt="$(grep -F "$KUS_RECEIPT" "$f" | tail -1)"
  [ -n "$receipt" ] || return 1   # return-class: predicate
  PI="$(grep -m1 '^ISSUE_PREFIX=' "$f")" PP="$(grep -m1 '^PRD_PREFIX=' "$f")" PN="$(grep -m1 '^PROJECT_NAME=' "$f")" \
  PQ="$(grep -m1 '^QA_COMPLETE_THRESHOLD=' "$f")" PM="$(grep -m1 '^POST_MERGE_PREP=' "$f")" \
  PC="$(_kit_us_region "$f" CODE_GLOBS)" PT="$(_kit_us_region "$f" TEST_GLOBS)" PR="$receipt" awk '
    skip { if ($0 == ")") skip = 0; next }
    /^ISSUE_PREFIX=/ && ENVIRON["PI"] != "" { print ENVIRON["PI"]; next }
    /^PRD_PREFIX=/ && ENVIRON["PP"] != "" { print ENVIRON["PP"]; next }
    /^PROJECT_NAME=/ && ENVIRON["PN"] != "" { print ENVIRON["PN"]; next }
    /^QA_COMPLETE_THRESHOLD=/ && ENVIRON["PQ"] != "" { print ENVIRON["PQ"]; next }
    /^POST_MERGE_PREP=/ && ENVIRON["PM"] != "" { print ENVIRON["PM"]; next }
    /^CODE_GLOBS=\($/ && ENVIRON["PC"] != "" { print ENVIRON["PC"]; skip = 1; next }
    /^TEST_GLOBS=\($/ && ENVIRON["PT"] != "" { print ENVIRON["PT"]; skip = 1; next }
    { print }
    END { print ""; print ENVIRON["PR"] }' "$n" > "$1"
}

# kit_us_role_lines <process/ROLES file or nothing> — what the project's role set adds to process/ROLES: a plain line for each role
# the project has and the kit's set does not, then a `-Role` line for each role the kit's set holds and the project's does not, minus
# the lines already there. Nothing on stdout when the sets agree.
kit_us_role_lines() {
  local r
  [ -n "$KUS_PROJ_ROLES" ] && [ "$KUS_PROJ_ROLES" != "$KUS_OLD_ROLES" ] || return 0   # return-class: predicate
  # The plain lines come first: the library never lets a `-Role` line empty the set built so far.
  for r in $(printf '%s' "$KUS_PROJ_ROLES" | tr '|' ' '); do
    case "|$KUS_OLD_ROLES|" in *"|$r|"*) ;; *) { [ -f "$1" ] && grep -qxE -- "$r([[:space:]].*)?" "$1"; } || printf '%s\n' "$r" ;; esac
  done
  for r in $(printf '%s' "$KUS_OLD_ROLES" | tr '|' ' '); do
    case "|$KUS_PROJ_ROLES|" in *"|$r|"*) ;; *) { [ -f "$1" ] && grep -qxF -- "-$r" "$1"; } || printf -- '-%s\n' "$r" ;; esac
  done
  return 0
}
