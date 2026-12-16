# REL-INTEGRATION — merge queue and release preparation

User authorization supersedes the earlier draft/hold instructions: merge open
PRs #573, #556, #557 and #558, resolve conflicts preserving current work, prepare
the next release, and integrate the independently owned REL-SITE redesign.

Owned release files: `project.godot` (version only), `docs/RELEASING.md`,
`.github/workflows/tests.yml` (run the new site UI contract alongside extraction),
`tools/site/test_extract_data.py` (release-version expectation only),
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
original four-test Mirror/Solar behaviour files.

Bullet Ballet #573 merged as `136fbc7b`, after all required head checks passed:
Linux/Web export+smoke, static site, and full GUT on Ubuntu and Windows. Each
platform reported **2,470 passing, four existing pending, 133,453 assertions**.
Complete CI logs were checked for parse errors/ignored scripts; none were found.
The local 2.1.0 Linux export also passed an 8,000-tick Crimson Vein smoke.
Canceled six redundant workflows from the zero-content reconciliation merges
after the verified Bullet Ballet head passed; current-main and final-release
checks remain active. These canceled runs are not claimed as test passes.

Version and player-facing release notes are prepared as 2.1.0; public tag is not
created by this metadata change. The separate site worker owns REL-SITE.

Site review found the existing extractor test pins version 2.0.0. This ticket
explicitly owns that assertion's update to 2.1.0 alongside the root version bump;
the test's data and behavior checks remain applicable. The new UI contract will
run in Static site CI. Review also found a classified-region image on the home
page and a search/filter recovery trap; REL-SITE's author corrected both.

## Website integration evidence

The redesigned site passed independent review after both issues were corrected.
Parent Chromium checks covered 1440/768/390px layouts, five region tabs with
mouse/keyboard, mobile menu and Escape, explicit hero/video playback, reduced
motion, manual search and empty-state recovery, modal Escape, and no-JavaScript
navigation. All 18 manual sections and 26 builds remain available without JS.

A final HTTP check exposed a CSS URL-base regression missed by the first static
contract: all 83 unique manual sprite backgrounds requested nonexistent files
under `css/sprites/`. The author changed these to concrete inline background
URLs, retaining project-subpath compatibility, and added a regression. Actual
computed-style URL requests now return **83/83 HTTP 200**. Final site suites are
15 UI contracts plus eight extractor tests, with the version expectation updated
to 2.1.0. Both suites passed in the integrated release tree. CI invokes both.
Independent review also approved the URL correction; the static build is about
23.5 MB and passes the Pages file/total-size guard.

Release/site work is consolidated on `release/v2.1.0`; final PR CI, deployment
and artifact provenance will be recorded in the PR/release handoff.
