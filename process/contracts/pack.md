<!-- KIT-CLASS: KIT — contract sheet: packs (list, verify, unpack, remove). See process/EXTRACTION.md. -->
# CONTRACT — packs

## 1. PURPOSE

Files the kit ships but most projects never read cost tokens in every grep and every agent's context.
A **pack** ships them inside the zip as one file nothing reads into, and gives the project a way to put
them on disk and to take them off again without a hand edit and without touching anything it changed.

## 2. HARD INVARIANTS

- **A pack is one git bundle holding one root commit; its tree is the files, at the paths they unpack to.** Reading
  one needs nothing past the kit's floor.
  *Why:* the kit's floor is git and bash; an archiver the floor does not name would be a second
  requirement every project meets at the first unpack.
- **A pack's bytes are a function of its members and the build epoch.**
  *Why:* the release gate that rebuilds the zip and compares it needs the same input to give the same file,
  and needs a different epoch to give a different one.
- **Members are regular files on a closed alphabet of path characters; a symlink, a gitlink, a `.git` component, a
  `..` component and two paths that differ only by case are refused, when the pack is built and again when it
  is read.**
  *Why:* git's own object check does not refuse every such path on every version, and a pack that wrote a hook, or wrote
  through a link, would run code at the next commit.
- **Reading a pack changes no byte of it, and unpacking changes no byte of a member.** Members are written
  with no filter, no line-ending conversion and no attribute; a pack that does not verify is refused, never
  repaired.
  *Why:* a root `.gitattributes` rule that rewrites line endings changes a pack's bytes on checkout, so the pack directory carries
  its own attributes file.
- **Unpack checks, for every pack it was asked for and for their paths together, before it writes anything, and never overwrites.**
  A member already on disk is left exactly as it is and counted; a symlink or a file where a directory must
  go, and two packs that write one path, a file where another needs a directory, or two paths that differ
  only by case, refuse with nothing written for any pack. Each member lands whole or not at all, and each path
  is recorded beside the pack before its member is written, so a write that fails or is interrupted partway
  leaves members that the record names.
  *Why:* a half-unpacked pack, or one written through a link, cannot be undone by the pack; a member the
  record does not name would be read on the next run as the project's own and left by `remove`.
- **Remove deletes only a member the record names that is still byte-equal to the pack's copy, then the
  record, and names every member it kept.** The record goes even when members were kept, so a second `remove` finds nothing to do.
  A directory it empties goes too, and one left holding only the temporary files of a killed unpack (`.kitpack.*`). An edited member, a member replaced by a link, a member under a
  link, a member git tracks (its case folded where `core.ignorecase` is true) and a file the project had before the
  unpack are the project's, and the record stays when git tracks it.
  *Why:* an edited file is work, a file the project had is not the pack's to take back, and a commit made an
  unpacked member the project's whatever the record says. The same rule the kit upgrade and `module.sh disable` apply.
- **Neither verb commits, and a refusal from a check changes nothing.** A write that fails partway is not a check: it
  leaves the members already written, and its message names the record. A `remove` that cannot delete a member (`pack-remove-failed`)
  stops there: the members before it are gone, the record stays, and running it again goes on.
  *Why:* what lands in the project's history is the project's decision.

## 3. REFUSAL CONDITIONS

- A name that is not a pack the project holds, or is not lowercase letters, digits and `-` ⇒ refuse; `list` names them.
- A pack that is not whole, breaks a rule in § 2, or sits in a file named for another pack ⇒ refuse, naming the file and the member; restore the pack from the
  zip or from git.
- A symlink or a file on the way to a member ⇒ refuse, nothing written for any pack; the message names the path.
- Packs that write one path, a file where another needs a directory, or two paths that differ only by case ⇒ refuse
  before any is written; the message names both packs and the paths.
- `verify` over a pack the project holds only partly (some members on disk, some not) ⇒ refuse (`pack-partly-unpacked`),
  naming the count and the unpack. *Why:* a whole pack file says nothing about the tree, and a gate that asked `verify`
  took a half-unpacked self-test for sound.
- `remove` with no name, or with `--all` ⇒ refuse: it takes one pack.

## 4. WHAT GREEN MEANS

1. `verify` exits 0 only when every pack named is whole, every member is allowed and the project holds it packed or unpacked.
2. `unpack` then `remove` leaves the tree as it was, apart from directories that were empty before; a file the
   project had before the `unpack` stays. So does a failed `unpack` followed by `remove`.
3. `remove` after an edit, or a commit of the member, keeps that member and says so; a second `remove`, with no record left, does
   nothing and says so.

## 5. MINIMAL INTERFACE

**In:** a command (`list`, `verify [<name>]`, `unpack <name>|--all`, `remove <name>`) and the packs in the
project's pack directory.
**Out:** a line per pack, or per kept member, and an exit status: 0 done, 1 a refusal that names its next step,
2 a usage error. `list` names every pack and then refuses (`pack-damaged`) when any is damaged. With no pack in the project, `list`, `verify`
and `unpack --all` say so and exit 0. `unpack` and `remove` print that nothing was committed, but for a `remove` that found nothing to do.
**Not in:** enabling a module, editing a pack, or a decision about what ships packed.

## 6. REFERENCE IMPLEMENTATION

> One implementation, not the definition.

- `scripts/pack.sh` — KIT-CLASS: KIT. The four verbs, over the reader.
- `scripts/lib/kitpack.sh` — KIT-CLASS: KIT. The format's one reader and builder; its header states the rules and
  its exit statuses.
