# REL-SITE — new-release web experience

Contract before implementation. Own `site/` (templates, CSS, browser JS,
web-only media), `tools/site/build_site.py`, new `tools/site/test_site_ui.py`,
and this progress note. Existing extractor tests remain unchanged. No game art
source folders or gameplay files are edited. Existing public download, play,
manifest, generated manual and region-data contracts remain functional.

Design: distinctive editorial arcade launch site, near-black/off-white/lime
with the game's neon media as the strongest accent. Large typographic masthead,
real gameplay hero, clear browser/desktop actions, cinematic footage, feature
story, interactive region selection and a cohesive searchable manual. No generic
dashboard-card layout. Responsive and keyboard-accessible; reduced motion,
lazy-loading and restrained animation are part of the implementation.

Done: built index/manual have no unresolved tokens or broken local references;
downloads reflect the same manifest/build as play; essential content works
without JS; mobile navigation, region controls, footage and manual search work.
Verify `python3 tools/site/build_site.py`, existing extractor tests, new meaningful
site UI/HTML contract tests, and browser desktop/mobile inspection. Independent
review before integration. Parent owns release version, PRs, merges and deploy.

Record implementation, failures, remaining work and test evidence here.

## Implementation — 2026-12-16

Ready for independent browser inspection and review in the isolated worktree
`/home/mojo/projects/pew-release-site`, branch `release/site-v2`. No commits,
pushes, merges, game-engine runs, or edits outside the owned files were made.

### Delivered

- Replaced the launch page with an editorial arcade layout: near-black and
  paper-white sections, acid-lime calls to action, cyan dossier accents,
  oversized Bungee masthead, asymmetrical rotated gameplay frame, and five
  numbered narrative chapters. Responsive layouts cover mobile through wide
  desktop without hiding essential navigation when JavaScript is unavailable.
- Browser play uses `./play/` throughout. Desktop targets retain the existing
  Windows/Linux x86_64 same-commit zip names. The manifest supplies file sizes
  and build provenance; relative download links work without its fetch.
- Featured arsenal studies (Sun Lance, Thunderang, Glacier Needle) are generated
  from the existing manual's build definitions, including exact names, layer
  labels, taglines, and actual captures.
- Five-region dossier selector is generated from the existing extractor. With
  JavaScript, it uses tab/tabpanel semantics, roving focus, Left/Right/Home/End
  keys and mobile horizontal scrolling. Without JavaScript, anchor navigation
  and all five dossiers remain readable. The fifth reveals only CLASSIFIED and
  the game's unlock line, with no finale preview, name, or boss in homepage HTML.
- Preserved all 18 generated manual sections, 25 tables, and 26 build studies.
  Redesigned its masthead, sidebar, tables, and screenshot viewer. Search covers
  prose and indexed rows/cards, composes with build filters, hides empty tables,
  reports results, and has clear/reset and no-results states. Wide tables have
  keyboard focus and accessible labels. Build images retain direct-link fallback.
- Hero motion is opt-in and pauses when hidden/offscreen or when reduced motion
  is enabled. Native tunnel-film controls retain explicit user playback. No
  autoplay, decorative flashing, or mandatory scroll-reveal effects.
- Added the verified full tunnel arsenal showcase as a 6.65 MiB H.264/AAC MP4
  plus an eight-second-frame WebP poster. Video metadata: 960×540, 30 fps,
  32.085 seconds. Source encoding/provenance is in `site/media/README.md`.
- Font files and their existing SIL OFL notices are copied into the static build.
  No external fonts, frameworks, package dependencies, or private URLs are used.

### Verification

- `python3 tools/site/build_site.py` — PASS; output is `build/site/` in this
  worktree, ready to serve for the parent browser pass.
- `python3 tools/site/test_extract_data.py` — PASS, 8 tests, unchanged.
- `TMPDIR=/tmp/opencode python3 tools/site/test_site_ui.py -v` — PASS, 11 new
  tests against a fresh temporary build. These verify unique landmarks/ARIA
  targets, all relative links and assets (except workflow-added game packages),
  play/download/manifest contracts, no-JS dossiers, finale classification,
  data-backed arsenal content, complete manual tables/cards, motion/media
  fallbacks, the 25 MiB media budget, escaping, and WCAG AA text-palette contrast.
- `node --check` on all four site scripts — PASS.
- `git diff --check` — PASS.
- Built media measured 20,835,396 bytes before the small media README; whole
  static build measured 23,490,035 bytes before that README/font notices.
  Both remain comfortably under the requested ~25 MB media budget.

### Failures / remaining handoff

No contract-test failures. Tool transport interrupted two patch attempts before
application; file state was checked before resuming. The dedicated search tool
also failed to unpack ripgrep in this environment; read-only shell enumeration
was used instead.

Parent owns browser inspection and independent code review. Suggested browser
checks: desktop/mobile masthead fit, mobile menu open/close/Escape, all five
region tabs with mouse and keyboard, reduced-motion behavior, user-started hero
and tunnel video, manual search (`dash`, `Sun Lance`, and a no-result string),
search + build-filter composition, image dialog close/Escape, and no-JS layout.
The Python build intentionally has an empty placeholder manifest; the release
workflow assembles `play/` and both zip files and writes final sizes/checksums.
Final package download/play smoke checks therefore belong to the parent deploy.
Release version and root-level release work remain parent-owned.

## Review corrections — 2026-12-16

Addressed R1/R2 from reviewer-owned `docs/progress/REL-SITE-REVIEW.md` and the
parent's 390px mobile screenshot finding. That report was read but not edited.

- **R1, classified imagery:** replaced the featured Shatterglass study with the
  existing Glacier Needle capture and its matching generated title, tagline,
  and layers. Its real capture metadata is `level_4`, Cel Shock, seed 24.
  Sun Lance is `level_2` and Thunderang is `level_3`. Inspected all three images,
  the social-sharing image, and a four-second-sampled tunnel contact sheet;
  the tunnel sequence shows Neon Reef. No capture was relabeled or regenerated.
  The generator now rejects any featured capture whose metadata points outside
  the public regions. The homepage media test checks every referenced image/video
  against public-region capture metadata or the inspected static-media set,
  including dynamically loaded hero media and social metadata.
- **R2, filter recovery:** an applied build category keeps its filter controls
  and section reachable even with zero matching cards. Search status names the
  applied category, while result counts still correctly report zero. Changing
  Poison to All retains `Thunderang` and brings back its matches. “Show the whole
  manual” now resets the query and category to All, restoring every build.
- **Mobile spacing:** added real whitespace after the optional hero line break,
  so hiding that break at mobile widths leaves “beautiful disaster.” separated.

### Regression coverage and verification

`test_site_ui.py` now has **14 tests**. In addition to expanded homepage provenance
coverage, it verifies that the generator rejects a capture reassigned to the
finale and that hero text retains word separation without a rendered line break.
The filter regression runs the actual shipped `manual.js` and `builds.js` using
Node's built-in VM against DOM/event fixtures serialized from generated manual
HTML. It exercises Poison → Thunderang → zero results, visible category recovery,
All → matching results with the query retained, and full reset → all 26 builds
and all 18 sections. It also covers a plain nonexistent-query reset.

The owned tests use Python stdlib plus the Node executable, with no npm packages,
network, or engine. CI integration remains parent-owned; Node must be available
for this runtime regression. Parent browser recheck should confirm the two
recovery paths and the corrected 390px tagline. Version metadata continues to
come from the untouched project; the parent owns the final v2.1 merge.

Final correction checks: static build **PASS** (`build/site/` refreshed), owned
frontend contracts **14/14 PASS**, unchanged extractor **8/8 PASS**, syntax checks
for the manual/build scripts **PASS**, and `git diff --check` **PASS**. No engine
runs, commits, or pushes. Ready for the parent's focused browser/reviewer recheck.

## Integrated sprite URL correction — 2026-12-16

Parent HTTP verification found manual sprites requesting `css/sprites/...` and
returning 404. The URL had been stored in an inline custom property but consumed
as `background-image: var(--img)` in `css/manual.css`; that consumption resolved
the relative URL against the external stylesheet. The earlier link test found
the literal URL in HTML and therefore missed the effective request base.

- `sprite_html()` now writes a concrete inline
  `background-image:url('sprites/...')`, resolved against `manual.html`.
  Removed the external stylesheet's `var(--img)` consumer. Numeric sizing/frame
  properties remain CSS variables.
- Added `test_sprite_background_urls_are_concrete_and_document_relative_under_project_subpaths`.
  It checks every rendered sprite against extracted sprite metadata, requires
  a concrete inline background URL rather than a deferred URL custom property,
  resolves it at both `/manual.html` and `/project/release/manual.html`, and
  verifies each resulting request maps to an existing built asset.
- Changed the hero edition label to **BULLET BALLET / v{{version}}**. The version
  remains project-derived; this worktree's project metadata was not edited.

Rebuilt `build/site/`: **99 rendered sprite backgrounds**, zero obsolete
`--img:` declarations. Static build **PASS**, frontend contracts **15/15 PASS**,
unchanged extractor **8/8 PASS**, `git diff --check` **PASS**. Parent owns HTTP
verification of rendered backgrounds on the integrated release and the focused
reviewer recheck. This is a fresh uncommitted delta after the parent's approved
commit; no amendments, commits, pushes, or engine runs were performed.
