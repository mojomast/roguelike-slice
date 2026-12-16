# REL-SITE — independent review

Reviewed 2026-12-16 against HEAD `27145b85a731f0771f03bc87f1140fd28ae7abbf`,
including the uncommitted changes and new files in `site/`,
`tools/site/build_site.py`, and `tools/site/test_site_ui.py`.

## Verdict: changes requested

Two P2 findings: the featured arsenal exposes finale imagery, and manual search
can hide the active filter needed to recover results. No P0/P1 implementation
defect found. The static build and all 19 Python checks pass, but those checks do
not exercise these interactions or prove packaged downloads work.

### R1 — P2: homepage still previews the classified finale through Shatterglass

**Location:** `tools/site/build_site.py:173–178`; rendered at
`site/index.html:81`. Coverage gap: `tools/site/test_site_ui.py:160–167`.

The newly featured `shatterglass` card uses `media/builds/shatterglass.webp`.
Its generated capture metadata is `level_5`, `Hive Forge`, seed 30. Inspecting
the actual WebP confirms the biomechanical backdrop and HUD; it even contains
the in-image text `STYLE: LEVEL ART: BIOMECH`. This image is displayed in the
homepage arsenal before visitors reach the sealed fifth dossier.

The region panel itself correctly omits the preview/name/boss, but the claimed
homepage-wide classification is therefore incomplete. The new classification
test only checks that the fifth panel has no `<img>` and that private strings
are absent from HTML source. It cannot detect spoilers embedded in another
homepage image.

**Requested correction:** feature a capture from one of the first four regions,
and extend the classification check to cover the capture levels of all featured
cards. The generated manual intentionally contains full reconnaissance; this
finding concerns the homepage's stated classification contract.

**Recheck:** all homepage gameplay images should have non-finale provenance;
the fifth dossier should retain its current classified treatment.

### R2 — P2: zero-result search hides the active build filter, and full reset leaves it applied

**Location:** `site/js/manual.js:31–49`, particularly lines 39 and 47;
`site/manual.html:32` (the “Show the whole manual” action).

Reproduction:

1. In the manual's Builds section, select **Poison**.
2. Search for **Thunderang**.
3. Both Thunderang matches are excluded by the active Poison filter. The code
   hides the entire Builds section, including its filter controls, and then
   hides the manual layout. The visitor sees “No signal” with no visible
   indication of the filter causing the miss or access to **All**.
4. Click **Show the whole manual**. Its shared `clear()` handler clears only the
   search input. Poison remains selected, so just 9 of 26 builds return, rather
   than the whole manual's builds.

A source trace using the generated HTML confirms 2 cards for
`Thunderang + All`, zero visible sections for `Thunderang + Poison`, and only
9 cards after clearing the query while Poison remains selected. This is a
recovery problem with the new composed filtering/no-results flow, not a request
to stop composing filters.

**Requested correction:** keep the active build-filter state and a way to clear
it accessible when its results disappear. Make the full-manual reset restore
the **All** category as well as clear the query.

**Recheck:** the sequence above must permit recovery without losing track of
the applied filter; “Show the whole manual” must restore all 26 build cards.

## Links, downloads, and matching-build assessment

- The relative `./play/` links and both exact zip filenames match the existing
  Pages workflow and manifest writer. All other local HTML links/fragments,
  images, CSS/font references, and the manifest link resolve in a fresh static
  build. No new wrong target or project-subpath error was found.
- Same-commit provenance is supplied by the release workflow, not enforced by
  the browser script. `.github/workflows/build-linux-web.yml:142–172` assembles
  the web export and both desktop zips from this workflow's checkout, then
  writes the manifest with `PAGES_COMMIT`. `tools/site/write_manifest.py:21–34`
  requires both zip files and computes their sizes and SHA-256 values.
  The new UI preserves this contract and safely uses text content for the stamp.
- **Manifest-fetch failure:** HTTP errors, invalid JSON, and network errors are
  swallowed at `site/js/site.js:73–90`. Fixed zip links remain usable if the
  archives exist. The UI retains “Size in manifest” and omits provenance; there
  is no explicit metadata-unavailable message. This behavior does not redirect
  the user to an unrelated release or disable a valid download.
- **Missing archive:** the UI does not check archive availability or provide an
  in-page recovery state. A missing zip navigates to the host's normal 404;
  a valid manifest or rendered size does not prove the download succeeds.
  GitHub Releases remains a separate visible link, not an automatic fallback.
  This limitation is substantially inherited from HEAD, rather than a newly
  introduced wrong-link regression.
- **Current preview:** `build/site/` contains neither `play/index.html` nor
  either zip. Its manifest has `files: []`, no checksums, and a null build date.
  Those links would fail on a plain static server serving this preview. This is
  the documented pre-packaging state, not grounds to reject the static build.
  The new link test deliberately exempts these three workflow-added outputs
  (`tools/site/test_site_ui.py:107–120`). Parent must smoke-test the assembled
  release's play URL, both actual downloads, and matching manifest hashes before
  calling download/release verification complete.
- The tunnel video's download link is fallback content *inside* `<video>`
  (`site/index.html:88`). Modern browsers supporting the element do not expose
  this content merely because its source fails to load/decode. A failed video
  therefore relies on native browser error UI; that inner link is not a visible
  network-error recovery action. The shipped MP4 itself decodes successfully.

## Other reviewed behavior

- **No-JS:** navigation is visible by default; search/motion controls are hidden;
  all five dossier articles, all 18 manual sections, 25 tables, and 26 build
  cards are present without JS. Images use real `src` values. Build images have
  direct-link fallback. The finale dossier's text and image handling are sound
  independently of R1.
- **Accessibility:** labeled landmarks and controls, unique IDs and valid ARIA
  references, focus styles, keyboard-focusable scrolling tables, and native
  dialog close/Escape behavior are supported by the markup/code. Region tabs
  implement roving focus, arrow keys, Home/End/Space, and labeled focusable
  panels. Browser-level focus restoration and scrolling remain with the parent.
- **Responsive:** source includes mobile navigation, one-column section
  layouts, horizontally scrolling region tabs/tables, and constrained dialog
  dimensions. Parent reported 1440/768/390 checks without exceptions or document
  overflow; this review did not independently run a browser or claim visual QA.
- **Motion/media:** hero playback is opt-in, with offscreen/document-hidden
  pauses and a pause on a change to reduced motion. Reduced-motion CSS disables
  smooth scrolling/animation. Explicit video playback remains possible with
  reduced motion, which is appropriate for user-controlled media. Tunnel video
  uses native controls and `preload="none"`. Hero retains its still-image
  fallback on initial playback rejection.
- **Manual completeness:** generation preserves all extracted sections, rows,
  and build studies. The modal uses the linked full image, a native modal focus
  boundary, a close button, and outside-bounds dismissal. R2 is the substantive
  search/filter defect found.

## Verification and integration notes

Executed successfully, with Python bytecode writes disabled:

- `TMPDIR=/tmp/opencode PYTHONDONTWRITEBYTECODE=1 python3 tools/site/test_site_ui.py -v`
  — **11/11 pass**, including a fresh temporary build.
- `PYTHONDONTWRITEBYTECODE=1 python3 tools/site/test_extract_data.py -v`
  — **8/8 pass**.
- `node --check` for all four site scripts — **pass**.
- `git diff --check` — **pass**.
- `ffprobe` and a complete `ffmpeg -v error … -f null -` decode of the tunnel
  showcase — **pass**; 960×540 H.264/AAC, 30 fps, 32.085 seconds, 6,971,962 bytes.
  Built media totals 20,836,406 bytes, below the 25 MiB contract.

Two parent-owned integration details:

1. `.github/workflows/tests.yml:54–58` runs the extractor/build/size checks but
   does **not** invoke the new `test_site_ui.py`. Its 11 contracts currently have
   local evidence only; CI green would not establish their ongoing coverage.
2. The current v2.0.0 output correctly comes from project metadata. The planned
   v2.1 release bump is expected. However, the existing extractor test pins
   `"2.0.0"` at `tools/site/test_extract_data.py:42`; the release integration needs
   an authorized corresponding test update or that existing CI check will fail.

Only this report was added by the reviewer. No implementation/test edits,
browser sessions, engine runs, commits, or pushes were performed.

## Focused re-review — 2026-12-16: APPROVED

**This verdict supersedes the initial changes-requested verdict above. R1 and R2
are resolved. No remaining code-review blockers were found in the corrected
REL-SITE scope.** Reviewed the corrections documented in `REL-SITE.md`, their
implementation, and the added regression coverage.

### R1 closed — non-finale featured media and generation guard

- `tools/site/build_site.py:172–177` now selects Glacier Needle instead of
  Shatterglass and rejects any featured capture outside the non-classified
  region set. This protects generation itself, rather than only the test.
- Independently inspected `site/media/builds/glacier_needle.webp`: its visible
  weapon label and cel-shaded environment agree with the Glacier Needle/Cel
  Shock provenance. Its image, title, tagline, and layers remain generated from
  the same manual card.
- `tools/site/test_site_ui.py:163–186` now checks referenced homepage media,
  including social metadata and dynamically loaded hero media, against public
  capture metadata/the documented inspected-media set. The separate negative
  regression changes a featured capture to the finale and requires generation
  to fail. These checks address the original coverage gap.

### R2 closed — accessible category recovery and complete reset

- `site/js/manual.js:38–49` preserves the Builds section, its navigation link,
  and the manual layout when an active category excludes all search matches.
  The active category is named in the status; the result count still reports
  zero and the no-results reset remains available.
- Selecting **All** uses the existing chip event path and retains the query.
  The full-manual reset at `site/js/manual.js:53–58` explicitly restores All
  before clearing the query and recomputing visibility.
- Reviewed the Node regression at `tools/site/test_site_ui.py:192–281`. It
  executes the shipped `manual.js` and `builds.js` against generated-content
  DOM/event fixtures; it does not substitute a copy of the filtering algorithm.
  It verifies Poison → Thunderang → accessible zero-result recovery, All →
  both Thunderang matches with the query retained, and full reset → every build
  and section. Its DOM adapter is appropriate to these assertions; actual CSS,
  focus, and viewport behavior remain browser checks.

### Mobile spacing and verification

`site/index.html:45` now contains a real space after the optional `<br>`, so
hiding that break does not join “beautiful” and “disaster.” The new text-content
regression verifies that separation.

Independent reruns:

- `TMPDIR=/tmp/opencode PYTHONDONTWRITEBYTECODE=1 python3 tools/site/test_site_ui.py -v`
  — **14/14 pass**, including a fresh temporary build and the Node behavioral test.
- `PYTHONDONTWRITEBYTECODE=1 python3 tools/site/test_extract_data.py -v`
  — **8/8 pass**.
- `node --check` for `manual.js` and `builds.js`, plus `git diff --check`
  — **pass**.

Parent reports a successful actual-Chrome 390px filter/reset regression restoring
all 26 builds. The corrected no-JS QA selector, `.region-panels>article`, matches
the generated markup; the earlier selector miss is not a site defect.

Approval is for integration of the reviewed site corrections. CI wiring, the
release-version assertion update, and assembled/deployed play/download/hash
evidence remain parent-owned release work, as agreed. This re-review changed
only this report and used no browser, engine, commits, or pushes.

## Final delta review — 2026-12-16: APPROVED

Reviewed only the uncommitted delta since
`2930992425e0cc715a4b9825c79c798df361d365`: the manual sprite URL correction,
its new regression, the hero edition label, and the accompanying handoff note.
**No blocking findings in this delta. Approved for parent integration.**

### Sprite URL correction

- `tools/site/build_site.py:94–100` now emits the actual
  `background-image:url('sprites/...')` declaration in the element's inline
  style. Its relative URL therefore uses the document base, avoiding the
  external stylesheet base involved in the previous custom-property
  substitution. `site/css/manual.css:31` removes the obsolete URL consumer.
  The existing copied sprite paths match this document-relative location.
- The change preserves escaped labels/URLs, the sprite's accessible image role,
  and the numeric frame/size properties used for strip rendering. No absolute
  site-root dependency was introduced, so a project-subpath deployment works.
- The new test at `tools/site/test_site_ui.py:136–153` checks every sprite's
  concrete declaration against generated metadata, rejects deferred URL custom
  properties, resolves both root and nested document paths, and checks the
  corresponding built files. The old implementation would fail the concrete
  declaration assertion. This specifically addresses what the earlier literal
  URL/file-existence audit missed.
- Read-only inspection of the refreshed output found **99 sprite backgrounds,
  83 unique URLs, and zero obsolete `--img:` declarations**, matching the scale
  of the parent's reported HTTP failures.

### Hero label

`site/index.html:41` changes only the edition copy to
`BULLET BALLET / v{{version}}`. The version token continues through the existing
project-metadata substitution; the current worktree renders
`BULLET BALLET / v2.0.0`, as expected before parent release integration.

### Verification and handoff

- Independently ran the new sprite regression with
  `TMPDIR=/tmp/opencode PYTHONDONTWRITEBYTECODE=1 python3 tools/site/test_site_ui.py -v SiteUiTest.test_sprite_background_urls_are_concrete_and_document_relative_under_project_subpaths`
  — **PASS**, including its fresh temporary site build.
- `git diff --check 29309924` — **PASS**.
- Parent owns the integrated **15 UI + 8 extractor** rerun and the actual
  computed-style HTTP recheck. The source-level correction and regression are
  approved; successful HTTP responses for the rendered sprite URLs still need
  that planned runtime evidence.

Only this report was edited during this delta review. No implementation/test
edits, browser sessions, engine runs, commits, or pushes were performed.
