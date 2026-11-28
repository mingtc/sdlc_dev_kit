<!-- KIT-CLASS: KIT — the arm directory of check-board.sh: where the files go, and a pointer to the contract. See process/EXTRACTION.md. -->
# scripts/check-board.d/ — extra arms

`check-board.sh` runs every `NN-<name>.sh` here after its lettered arms, in file-name order, each as
a `[+<name>]` arm of the report. The directory ships with this file alone: add an arm by adding a
file, remove it by removing the file. Only `<NN>-<name>.sh` is run. The report names every other file
here, this one and dot files aside, as not run, so a helper shows there; one that declares itself
`deciding` leaves the board not clean. A missing or empty directory runs nothing.

What an arm must declare, read, print and return is stated once, in
[`process/contracts/drift-report.md`](../../process/contracts/drift-report.md) § 5.
