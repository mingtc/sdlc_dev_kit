<!-- KIT-CLASS: MIXED — the shape is the kit's; the rows are this project's: its model and effort per work class. See process/EXTRACTION.md. -->
<!-- KIT-DISPOSITION: FILL — not done until no `<fill in>` cell remains; a row for a class this project does not use says DECLARED NONE anywhere in it. -->
# MODELS.md — this project's model ladder

One row per work class: the model and the effort a leg of that class is dispatched with. What the classes
are, the riders that bind every row and who ratifies the table are in
[`.claude/roles/orchestrator.md`](../.claude/roles/orchestrator.md) § Model & effort contract; this file is
the project's own instance of it, so the kit's upgrade never replaces it once a row is filled. Fill a row
with `./scripts/set-models.sh`, which writes it and the class's leaf-worker pin together.

| Role / work class | Model | Effort |
| --- | --- | --- |
| **Orchestrator** (this role) | `<fill in>` | `<fill in>` |
| **Refactorer** | `<fill in>` | `<fill in>` |
| **PM-hat mint** | `<fill in>` | `<fill in>` |
| **Spike / probe** (`spike-worker`) | `<fill in>` | `<fill in>` |
| **Dev** | `<fill in>` | `<fill in>` default; higher for risk-surface / genuinely hard work; the top tier only by PM sign-off |
| **QA** | `<fill in>` | `<fill in>` default; higher for `Major` / risk-surface reviews |
| **XS / mechanical (any role)** | `<fill in — the cheaper model>` | `<fill in>` |
| **Cleanup / classifier** | `<fill in>` | `<fill in>` |
