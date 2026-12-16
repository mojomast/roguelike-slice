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

## Integration progress

Independent audit: `REL-PR-AUDIT.md`. The original reflection, Mirror and Solar
commits and all behaviour/test blobs were already on main. Deepened the shallow
history, merged current main into each stale PR head, and checked the index
against main before committing each resolution: **zero tree differences**.

Merged through GitHub (normal merge, no admin bypass):

- #556: `86f76a64` (reconciled head `371e6c7f`).
- #557: `187645b6` (reconciled head `bc3f991a`).
- #558: `817a0e12` (reconciled head `20feb636`).

The tree at `817a0e12` is identical to pre-integration main `27145b85`.
Current status evidence and both implementation/test/UID sets were retained.
Fresh Godot 4.8 weapon/rearview checks passed **287 tests, 17,155 assertions**;
logs contain no script parse errors or ignored suites. This includes the two
original four-test Mirror/Solar behaviour files. Wider 573 CI remains in flight.

Version and player-facing release notes are prepared as 2.1.0; public tag is not
created by this metadata change. The separate site worker owns REL-SITE.
