# Releasing Shotty Pew Pew 2

How the game is built for Windows, Linux and the browser (HTML5), how CI does it,
and what to know before shipping each build. Godot is pinned in
`tools/godot_version.txt` (4.8-stable); the export templates must be the same
version.

| Platform | Preset | Output | Size (4.8, v2.0.0 content) |
|---|---|---|---|
| Windows x86_64 | `Windows Desktop` (PCK embedded) | `build/ShottyPewPew2.exe` | 284 MB exe, 221 MB zipped |
| Linux x86_64 | `Linux` (PCK embedded) | `build/linux/ShottyPewPew2.x86_64` | 257 MB, 214 MB as `.tar.gz` |
| Web (HTML5) | `Web` (single-threaded) | `build/web/index.html` + `.pck` `.wasm` `.js` | 215 MB (193 MB pck + 32 MB wasm), 194 MB zipped |

Almost all of the size is the lossless level art (about 160 MB) and music (about 25 MB).

## Build locally

```bash
tools/release/install_templates.sh          # one-time: Linux, Windows and single-threaded Web templates (~200 MB)
tools/release/export.sh                     # linux + web + windows  (or: export.sh web)
tools/release/package.sh                    # .tar.gz / .zip archives + SHA256SUMS in build/
```

`export.sh` finds Godot the same way `tools/run_tests.sh` does (`$GODOT`, `.godot-bin/`, `godot` on
PATH, otherwise it downloads the pinned build). On Windows, `tools\export.ps1` still builds the `.exe`.
Exporting the Windows build from Linux works because the PCK is embedded and nothing is code-signed.

Smoke tests:

```bash
# Linux/Windows: boots, runs 120 frames of autoplay, exits 0
build/linux/ShottyPewPew2.x86_64 --headless --quit-after 120 -- --autoplay --seed=7
# Web: serves build/web, drives headless Chrome through intro -> title -> gameplay, saves screenshots to
# build/web-smoke/, fails on any script error. Needs Node 22+ and Chrome/Chromium.
node tools/release/web_smoke.mjs
# By hand (no special headers needed):
python3 -m http.server 8080 --directory build/web      # then open http://localhost:8080
```

Game arguments such as `--autoplay` go after a bare `--` on the exported binaries.

## CI

| Workflow | When it runs | What it does |
|---|---|---|
| `release.yml` (Windows) | push of a `v*` tag, manual run, and PRs that touch export/engine/release files | Builds and smoke-runs the `.exe` on `windows-latest`, uploads `ShottyPewPew2-windows-x86_64` as a workflow artifact, and on a tag attaches the zip to the GitHub release |
| `build-linux-web.yml` | same triggers (PRs also when `src/gpu_fx` or `src/vfx` change) | Builds Linux and Web on `ubuntu-latest`, headless smoke-runs Linux, smoke-tests the Web build in headless Chrome, uploads `ShottyPewPew2-linux-x86_64`, `ShottyPewPew2-web` and `web-smoke` (screenshots and console log); on a tag attaches Linux and Web archives to the release |
| `tests.yml` | every PR | GUT on both OSes. `tests/release/test_web_export_guard.gd` there fails a PR that adds code the Web export cannot compile |

Nothing is built for a release unless a `v*` tag is pushed. Tags and releases are a human step:

```bash
git tag v2.0.0 && git push origin v2.0.0     # builds all three and attaches them to the v2.0.0 release
```

A tag with a hyphen (`v2.0.0-rc.1`) is published as a pre-release. Keep `config/version` in `project.godot`
(currently `2.0.0`) in step with the tag. There is no code signing: Windows SmartScreen will warn on first run.

### Publishing the Web build

The zip (`ShottyPewPew2-web.zip`, `index.html` at its root) runs on any static host. It is single-threaded, so it
needs **no** SharedArrayBuffer and **no** COOP/COEP headers.

- **itch.io**: new project, kind "HTML", upload the web zip, tick "This file will be played in the browser", set the
  viewport to 1280x720, leave "SharedArrayBuffer support" off. Check itch's current per-file size limit against the
  193 MB pck before uploading.
- **GitHub Pages** (optional, off by default): the `deploy-pages` job in `build-linux-web.yml` publishes the Web build on
  a `v*` tag, but only after the repository owner changes two settings (agents must not change these):
  1. Settings, Pages, Build and deployment, Source: **GitHub Actions**.
  2. Settings, Secrets and variables, Actions, Variables: add `DEPLOY_PAGES` = `true`.

  Read-only check afterwards: `gh api repos/<owner>/<repo>/pages --jq .build_type` prints `workflow`, and the next
  tag's run shows a green `deploy-pages` job with the site URL.

## Web: what is different

The Web build always uses the **Compatibility** (OpenGL ES 3 / WebGL 2) renderer, whatever
`project.godot` says. Checked in headless Chrome (SwiftShader): the title screen, intro, HUDs, shaders (CRT, grade, distortion, heat
haze, dissolve, beams), particles, music and gameplay all render and run with no script errors.

What degrades or changes:

- **Neon Storm** runs on its CPU path (about 1.2k motes) instead of the 65k-mote compute-shader path, which needs
  `RenderingDevice`. The Web templates do not contain `RenderingDevice` at all.
- **Blood metaball pass** is off (`GoreFluid.supports_metaball()` is false without a RenderingDevice); droplets and
  decals still draw.
- **2D MSAA** is not supported by the Compatibility renderer. Godot logs one warning at start-up; the game is not
  affected, edges are just not multisampled.
- **Threaded loads** (`TrackArt` uses `ResourceLoader.load_threaded_request`) still work, but the single-threaded build
  loads on the main thread, so level changes can hitch more than on desktop.
- **Size and first load**: about 225 MB to download before the title screen. Let the host gzip/brotli text files
  (`.js`, `.wasm`); the pck is already compressed art and does not shrink further. Shrinking the art (lossy import for
  the Web) is the main follow-up if load time matters.
- **Input and window**: no command-line arguments (so no `--autoplay`); browsers require a click or key press before
  audio starts; F11 uses the browser's fullscreen; Pause, Quit does nothing useful in a tab; saves live in the
  browser's IndexedDB (`user://`) and are lost if the user clears site data.
- **Mobile browsers** are untested (keyboard-only game).

### Keeping the Web build compilable

Never name `RenderingDevice`, `RD*` classes, `Texture2DRD` or `RenderingServer.get_rendering_device()` in a script
under `src/` other than `src/gpu_fx/gpu_field_compute.gd` and `src/gpu_fx/render_device_probe.gd`. A script that does
fails to parse in the Web export, and every script that depends on it fails with it. Use
`RenderDeviceProbe.has_device()` to ask whether a RenderingDevice exists, and load the compute backend by path
(`load("res://src/gpu_fx/gpu_field_compute.gd")`) only when it returns true. `tests/release/test_web_export_guard.gd`
enforces this.

## Desktop notes

- **Windows and Linux** use Forward+ (Vulkan) and fall back to OpenGL 3 when Vulkan is missing
  (`rendering_device/fallback_to_opengl3`). To force the Compatibility renderer, run the binary with
  `--rendering-method gl_compatibility`.
- **Neon Storm density**: on Forward+ (Windows and Linux with Vulkan or lavapipe) the cosmetic Neon Storm field runs its
  65k-mote compute path, which draws a dense speckle over the whole playfield. On Compatibility (Web, or
  `--rendering-method gl_compatibility`) it runs the 1.2k-mote CPU path and the screen is much calmer. This is the feature
  working as built, not a driver artefact, but it is the biggest visual difference between the desktop and Web builds and
  makes screenshots look noisy.
- The Linux binary needs X11 or Wayland, OpenGL/Vulkan drivers and ALSA/PulseAudio like any Godot 4 game. It is built on the
  Godot 4.8 template, not in a container, so very old distributions may lack a new enough glibc.
- macOS is not built (no preset, no signing/notarisation).

## Regenerating screenshots and sizes

`tools/release/export.sh` prints the sizes. `tools/release/web_smoke.mjs --out <dir>` writes
`1-intro.png`, `2-title.png`, `3-gameplay.png`, `4-gameplay-later.png` and `console.log`.
