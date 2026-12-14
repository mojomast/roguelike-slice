# WEB-SHRINK

Web export only. Desktop import settings and presets stay lossless.

## Done

- `tools/release/web_shrink/` export plugin. Runs only for the `web` feature tag.
  Lossy WebP (quality 0.8) for backdrops whose long edge is at least 1024 px, and only
  when the WebP is under 85% of the lossless `.ctex`. HUD, UI and strips stay lossless.
  Music in `assets/music/` at or above 200 KB is re-encoded to 96 kbps Vorbis (ffmpeg);
  loop, BPM, beat count and bar beats are copied. `assets/audio/` is untouched.
- Web preset excludes `*_contact.png` and `contact_sheet*`. Every preset excludes the
  plugin scripts so `EditorExportPlugin` is not compiled into a player. `thread_support`
  stays false.
- `tools/release/export.sh` requires ffmpeg for web and fails if `build/web` or any file
  in it reaches 100 MiB. CI installs ffmpeg in `build-linux-web.yml`.
- Tests: `tests/release/test_web_shrink.gd` plus the existing web-guard and asset-contract tests.

## Measured (Godot 4.8-stable, this tree)

| | Before | After |
|---|---|---|
| `build/web` | 225,211,228 bytes (`du` 215M) | 67,523,159 bytes (`du` 65M) |
| `index.pck` | 192,862,844 | 35,174,776 |
| `index.wasm` | 32,012,415 | 32,012,415 |
| zip of `build/web` | (docs had 194 MB) | 42,151,544 |
| Linux binary | 268,690,824 | 268,690,872 (+48 bytes, embedded `project.godot` plugin path) |

Export log: `lossy textures=163 (~117434 KiB saved vs ctex), music=16`. No `contact_sheet` string in the pck.
Headless Chrome smoke: intro, title, gameplay, 0 fatal console lines, `single-threaded`, `crossOriginIsolated` false.
Linux `--headless --quit-after 120 --autoplay --seed=7` exited 0.

## Left

Nothing for this ticket. Do not tag or deploy Pages.
