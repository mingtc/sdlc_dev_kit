# KIT-CLASS: KIT — the module source a script reads, loose modules and module packs in one tree. See process/EXTRACTION.md.
# =============================================================================
# scripts/lib/pack-overlay.sh — sourced by scripts/module.sh and scripts/kit-init.sh, never run on its own.
# A module the zip ships packed is read where it lies: nothing is unpacked into the project.
#
#   kit_mod_src_overlay <kit-root> <dest> [--manifests]
#       Makes <dest>/modules/<name>/ for each module <kit-root> ships: a link to the loose directory, or
#       a link into a scratch unpack of the module's pack. The caller sets KIT_MOD_SRC=<dest>, and
#       removes <dest> (it belongs under KIT_MOD_TMP). Nothing under <kit-root> is written.
#       --manifests unpacks only each packed module's module.manifest, which is all `list` reads.
#       A pack whose own ref names another pack is refused, as `scripts/pack.sh` refuses it.
#       A pack is read for its member list first and unpacked only when it holds
#       modules/<its name>/module.manifest, so a pack of anything else costs one listing.
#       A module that is both loose and packed is read loose: its name goes in KIT_MOD_SHADOWED
#       (space-separated; empty when none). A pack the reader cannot read is named on stderr and left out.
#       Status 1, with the cause on stderr, when <dest> cannot be written.
# =============================================================================

kit_mod_src_overlay() {
  local root="$1" dest="$2" only="${3:-}" kp="$1/scripts/lib/kitpack.sh" dir ext pk n d members
  KIT_MOD_SHADOWED=""
  mkdir -p "$dest/modules" || { echo "Error: could not make $dest/modules." >&2; return 1; }
  for d in "$root"/modules/*/; do
    [ -f "${d}module.manifest" ] || continue
    ln -s "${d%/}" "$dest/modules/$(basename "$d")" || { echo "Error: could not link ${d%/} into $dest/modules." >&2; return 1; }
  done
  [ -f "$kp" ] || return 0
  # The names live in the reader, so nothing here spells them.
  read -r dir ext <<< "$( . "$kp" >/dev/null 2>&1; printf '%s %s' "${KIT_PACK_DIR:-}" "${KIT_PACK_EXT:-}" )"
  [ -n "$dir" ] && [ -n "$ext" ] || return 0
  for pk in "$root/$dir"/*."$ext"; do
    [ -f "$pk" ] || continue
    n="${pk##*/}"; n="${n%."$ext"}"
    if ! members="$(KITPACK_EXPECT_NAME="$n" sh "$kp" ls "$pk" 2>/dev/null </dev/null)"; then
      echo "module source: the pack $n cannot be read, so a module in it is not listed. Next: ./scripts/pack.sh verify $n says what is wrong." >&2
      continue
    fi
    W="modules/$n/module.manifest" awk '{ sub(/^[0-7]* /, "") } $0 == ENVIRON["W"] { f = 1 } END { exit !f }' <<< "$members" || continue
    if [ -e "$dest/modules/$n" ]; then KIT_MOD_SHADOWED="${KIT_MOD_SHADOWED:+$KIT_MOD_SHADOWED }$n"; continue; fi
    mkdir -p "$dest/.pk/$n" || { echo "Error: could not make $dest/.pk/$n." >&2; return 1; }
    if [ "$only" = --manifests ]; then
      mkdir -p "$dest/.pk/$n/modules/$n" \
        && KITPACK_EXPECT_NAME="$n" sh "$kp" cat "$pk" "modules/$n/module.manifest" > "$dest/.pk/$n/modules/$n/module.manifest" 2>/dev/null </dev/null
    else
      KITPACK_EXPECT_NAME="$n" sh "$kp" unpack "$pk" "$dest/.pk/$n" >/dev/null 2>&1 </dev/null
    fi || { echo "module source: the pack $n could not be read, so its module is not listed. Next: ./scripts/pack.sh verify $n says what is wrong." >&2; continue; }
    ln -s "$dest/.pk/$n/modules/$n" "$dest/modules/$n" || { echo "Error: could not link the module $n into $dest/modules." >&2; return 1; }
  done
  return 0
}
