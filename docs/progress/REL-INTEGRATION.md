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

## Corrected release revision

- Release/site PR #574 merged as `ea15260cb2c737545049594f81afd9f0564ec44b`.
- Cel Shock Continue/bonus modal fix PR #575 was retargeted to main and merged
  as **`cc649f1424132d083147054444b470c0f8750f16`** after full CI passed.
- Fix head `b2fe7656`: workflow `49702776216` passed on Ubuntu and Windows,
  each with **2,472 passing tests, four existing pending, 133,576 assertions**.
  Full logs were inspected: no script/parse failures or ignored test scripts.
  Static site checks passed: eight extractor and fifteen UI tests.
- The fresh native Windows build at the fix head passed in `49702767381`;
  archive CRC and executable format were validated before candidate delivery.
- Final Linux/Web/Pages workflow **`49707857099`** and native Windows workflow
  **`49707857162`** were dispatched on main. Both report exactly the corrected
  `cc649f1424132d083147054444b470c0f8750f16` source revision.

Final build completion, artifact/public-download verification and deployed play
checks remain pending. No public tag or GitHub release has been published by
these operations. Weapon Identity/freeplay changes remain on their integration
branch and are not part of this 2.1.0 revision.

## Final artifact and public deployment verification

Both final workflows passed at `cc649f1424132d083147054444b470c0f8750f16`;
Pages deployment completed 2026-12-16T03:19:00Z. Public downloads/manifest.json
reports that same full SHA. Downloaded both public ZIPs and verified size,
SHA-256, every member's CRC, expected single executable and Linux startup.

| Artifact | Bytes | SHA-256 |
|---|---:|---|
| Native Windows ZIP | 272956417 | `134d628d910ea51679b30d3ce9688d27e827d6ce9107bc4ef3aafc2a029a4e9b` |
| Native Linux tar.gz | 264491177 | `773ea778aa99dcd19585b53c33d9c0a047e41919c3e2098c93afd30b02de4114` |
| Web ZIP | 55362978 | `2129bc2f6be039fb19510e7808bfd093d00de6ff77d5adbdbaa09ad782800669` |
| Public Windows ZIP | 83061755 | `91d830c19346d8c5fdb07c3679801e425bc3837035ec6fc454854d494f083db7` |
| Public Linux ZIP | 76002712 | `b98d3484c900d1525dddad4756b3f75ba1f5b8267482a1c031c4b653659a63d9` |

Native archives passed integrity/format checks (x86_64 PE and executable ELF).
CI smoke-ran Windows/Linux and rendered Web. Parent also smoke-ran the actual
public Linux executable for 180 frames with no errors, and loaded the actual
deployed `/play/` in Chromium: intro/title -> keyboard start -> moving/firing,
1280x720 canvas, non-isolated single-threaded runtime, no fatal console events.
Screenshots: `/tmp/opencode/site-qa/public-play-{title,game}.png`.

Deployed home/manual tested at 1440/768/390px: no page-level horizontal overflow
or JS exceptions; wide manual tables and region tabs remain in their intended
scroll containers. Region tabs/keyboard, reduced motion, video, mobile menu,
manual search/reset and image viewer all passed actual interactions.

Complete build-log inspection found first-import font/theme load messages in
the Pages job and cached-second-export WebShrink zero-counter messages already
documented in RELEASING.md. Both final Pages packs satisfy size guards; the
public executable and browser runtime load successfully without those errors.
Known engine shutdown resource diagnostics remain; no ignored script suite or
runtime script failure is being hidden by the success status.

Release artifact provenance/checksums are staged in the disk-backed final
artifact folder. Public tag/release publication remains a separate action.

Draft release prepared with all three verified native/web archives, checksums,
provenance and notes: https://github.com/mojomast/roguelike-slice/releases/tag/untagged-dfe154323b68860d4131
API confirms `isDraft=true`, `publishedAt=null`, target `cc649f14` and five
uploaded assets. `git ls-remote --tags origin refs/tags/v2.1.0` returns no tag.
The site is deployed; the GitHub release remains unpublished.
