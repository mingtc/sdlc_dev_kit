<!-- KIT-CLASS: KIT — a blank shape: the release notes this project's users read. Before the first release copy it to RELEASE_NOTES.md at the root; from then on it is the project's. See process/EXTRACTION.md.
     LINKS IN THIS FILE ARE RELATIVE TO WHERE IT LANDS — ./ — the project's root.

     HOW TO WRITE A VERSION'S SECTION
     - One section per version, the newest first. The date is the day you release. This file is the master: the project's releases page, where it has one, gets a copy, which scripts/release.sh prints.
     - Write for the people who use the product, in words they use themselves. For each change say what they can do now, or what no longer goes wrong. Read it aloud to someone who has never seen the code.
     - For a library, the user is a programmer: name the public functions and flags that changed, every dependency added or moved to another version, and the known limitations.
     - Leave out what no user can see: refactoring, tests, how the work was run, the ids of cards and requirements. An optional CHANGELOG.md is the place for those.
     - Leave out a heading with nothing under it. A tiny release needs one sentence and no heading.

     Good:  - You can sort photos by the day they were taken. Before, the newest upload always came first.
     Bad:   - Refactored PhotoRepository to support pluggable sort keys (KIT-0042).

     AT THE FIRST RELEASE, add this near the top of README.md, the file's name as a link, and keep it to the newest version:

     ## What's new

     **v1.0.0** (1 March 2026): <the opening sentence of its section>. All versions: RELEASE_NOTES.md

     Delete this comment once you know it. -->
# Release notes

What changed for the people who use <project name>, the newest version first.

## [X.Y.Z] — YYYY-MM-DD

<one sentence: the change most people will notice first>

### New

- <something people can do now that they could not do before>

### Better

- <something that already worked and is now faster, clearer or easier; say how it was before>

### Fixed

- <what went wrong, as the person saw it, and that it no longer does>

### What you need to do

- <a step someone must take when they update; without one, leave this heading out>
