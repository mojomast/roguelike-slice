# BB-blood — Crimson Vein

Contract: inspect normal level 3 and c6766a83, restore wet scenery and visible
gore at high, respect settings and isolate other levels. Own `src/stage/parallax_backdrop.gd`,
`src/stage/track/track_terrain_chunk.gd`, `src/skins/skin_library.gd`,
`src/vfx/gore/gore_{particles,decals,drips,vignette,system}.gd`,
`src/vfx/gore/heartbeat_pulse.gd`,
`src/vfx/gore/shaders/{flesh_pulse,gore_decal,gore_gib}.gdshader`,
`tests/stage/test_blood_presentation.gd`.
Checks: `test_tracked_blood_stage_and_boss_art`, `test_live_blood_options`,
`test_blood_kit_and_drips_at_high` and
an external compatibility-renderer capture. Parent handles imports, GUT and CI.

## Findings and changes

- The normal `--level=level_3` run uses Crimson Vein, Heart of the Vein and
  `level_3_track`. As at c6766a83, `keep_tiled_backdrop` skips the six segment
  sky/far/mid/near sets; the five authored decorations stream on terrain chunks.
  The four `bg_l3a_*` layers resolve to `backgrounds/`; despite their `bg_l1b_*`
  names all three boss aliases resolve to level 3 `boss_bg/`. The art, level,
  track and shader sources were unchanged since that revision. Stage 3 gained
  typing metadata; larger enemy bursts and combat-density dimming came later.
- The flesh shader multiplied already-textured fragment COLOR by the texture
  again, crushing reds and alpha. The gib and decal shaders multiplied the
  selected frame by unrelated whole-atlas samples. Preserve vertex tint/opacity,
  use one frame, and add glossy moving folds near the walls. Terrain, stage and
  boss share live options. Off leaves the painted level intact, including drips
  baked into the backgrounds; low/medium scale the effect. Reduced motion or
  reduced flashes suppress pulse animation. Clarity reduces the gloss and drip rate.
- Resolve gib, drop, stain, pool and edge kits through the blood art set at
  warm-up. Drops now form well below the ceiling and are more frequent at high.
  No change to particle budgets, gameplay or other level art.

## Verification / remaining

Godot 4.8 Compatibility (Xvfb/llvmpipe), seed 7, imported pre-change snapshot
and a temporary copy with presentation fixes: 4 stage layers, 3 forced boss
layers, 70 droplets and 8 gibs for a synthetic leech death, 4 → 9 live drips,
zero live particles/gibs after switching off. Burst captures show intact chunks,
pool and brighter walls. Both runs reported two leaked instances and one resource
at forced shutdown. This is an opening-stage probe, not a complete boss fight,
Forward+ check, or separate checkout of c6766a83. Parent to rerun after import
and final options changes: `bash /tmp/opencode/bb_blood.sh after "$PWD"` writes
`/tmp/opencode/bb-after-{stage,burst,boss,off}.png`; compare `bb-before-*`.
GUT, generated test UID and CI pending parent.
