# REL-INTEGRATION — merge queue and release preparation

User authorization supersedes the earlier draft/hold instructions: merge open
PRs #573, #556, #557 and #558, resolve conflicts preserving current work, prepare
the next release, and integrate the independently owned REL-SITE redesign.

Owned release files: `project.godot` (version only), `docs/RELEASING.md`,
`.github/workflows/tests.yml` (run the new site UI contract alongside extraction),
`docs/releases/v2.1.0.md`, `BACKLOG.md`, this note. Conflict resolution in the
existing heads owns `docs/evolution/STATUS.md`, `docs/progress/EVO-WPN-MIRROR.md`,
`docs/progress/EVO-WPN-SOLAR.md`, the two mirror/solar behaviour scripts and
their existing named tests/UIDs. The original PR contracts still define these
behaviours; don't regress already-landed implementations to clear a conflict.
No `.tscn` or `.tres` conflicts may be hand-edited.

Done: all four PRs merged (or an evidenced identical-content integration), final
site/release changes merged, version/notes/artifacts aligned, required CI green,
browser and exported-build checks passing, Pages site deployed via the existing
workflow. Prepare release artifacts and notes; keep final tag/public release
publication distinct from this preparation unless explicitly requested.

Named checks: existing `test_mirror_engine_behaviour.gd`,
`test_solar_lance_behaviour.gd`, weapon-folder GUT tests; full Ubuntu/Windows GUT
CI; Linux/Web/Windows export smoke; site build/extractor/UI contracts and real
desktop/mobile browser checks. Inspect logs for ignored/failed-to-parse suites,
not just runner exit codes. Scan added content for secrets/private hosts before
push. Record merge hashes, evidence, failures and remaining tasks here.
