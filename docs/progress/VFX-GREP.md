# VFX-GREP: grep test for raw VFX node construction

Ticket: `BACKLOG.md` -> VFX-14 "Remaining: add
`test_gameplay_never_instances_vfx_nodes`, a grep test that `src/` outside
`src/vfx/` has no `VfxInstance.new` or `GPUParticles2D.new`."

## Done

- Added `tests/vfx/test_vfx_architecture.gd` (plus its Godot-generated `.uid`).
  - `test_gameplay_never_instances_vfx_nodes` walks `res://src` recursively with
    `DirAccess`, skipping `res://src/vfx/` and `res://src/gpu_fx/`, reads every
    `.gd` with `FileAccess.get_file_as_string`, and fails on any line containing
    `VfxInstance.new`, `GPUParticles2D.new` or `CPUParticles2D.new`.
    A failure lists each hit as `res://path.gd:<line>: <source line>`.
  - `test_scan_covers_src` asserts the walker visited more than 100 `.gd` files
    (currently 238 outside the skipped folders, 287 total under `src/`), so the
    scan cannot silently pass on an empty/mis-rooted walk.
- Nothing is hard-coded to a path outside `res://src`; the skip list, forbidden
  tokens and the 100-file floor are consts at the top of the file.

## Violations on main

None. The only occurrences in the tree are where they belong:

- `src/vfx/vfx_pool.gd:56` -> `VfxInstance.new()`
- `src/vfx/blocks/emitter_block.gd:19` -> `CPUParticles2D.new()`
- `src/vfx/blocks/emitter_block.gd:81` -> `GPUParticles2D.new()`

No `src/` files were edited; no gameplay code was routed through `VfxBus`.

## Tests run (headless, `tools/run_tests.sh`, this sandbox)

| Command (`-gselect=...`) | Scripts | Tests | Passing | Asserts | Result |
|---|---|---|---|---|---|
| `test_vfx_architecture.gd` | 1 | 2 | 2 | 3 | pass |
| `test_vfx_bus.gd` | 1 | 8 | 8 | 17 | pass |
| `test_vfx_defs.gd` | 1 | 6 | 6 | 855 | pass |
| `test_asset_contract.gd` (key rule) | 1 | 4 | 4 | 453 | pass |
| `test_level_one_art.gd` (key rule) | 1 | 16 | 16 | 518 | pass |

The full GUT suite was not run here, per the velocity test rule; GitHub CI
(ubuntu, windows) is the full-suite gate (AC-099).

## Left / notes

- No new sprite keys, so `docs/ASSET_CONTRACT.md` and the level 1 art alias
  table needed no change; the contract suites above still pass.
- `git status` shows many untracked `*.import` files for pre-existing untracked
  art and some `src/**/*.uid` files produced by the import pass. None were
  created by this ticket's edits; the working tree changes for this ticket are
  only the two test files and this note.
- Assumption: the ticket's "outside `src/vfx/`" also exempts `src/gpu_fx/`, as
  the spec states; the cloud-GPU field owns its own particles/rendering.
