# BB-02/03/04/05/07/08 — combat clarity

Contract: BulletField, new bullet shader/helper, ParallaxBackdrop,
AccessibilityOptions and MetaOverlay. Retain batched rendering while giving
all hostile skins outlined luminous class cues above friendly fire, suppressing
friendly alpha and backdrop brightness under pressure and exposing a persistent
clarity preset. Honour reduced motion, contrast and colour correction.

Checks: new `tests/bullets/test_combat_clarity.gd` (mixed teams, cue materials,
density and backdrop, motion and persisted preset), existing bullet, stage,
core and UI suites. Parent session owns Godot import, UIDs and test execution.

## Handoff

Implemented the live BulletField rendering path with one lazy MultiMesh per
definition/team pair. Shared definitions split only when both teams use them.
Hostiles draw at Z 50 above friendly Z 40. The single-pass shader uses the
skin as interior detail; class silhouette, ink edge and hot core remain visible
independently of texture alpha. ProjectileClassStyle supplies shape, stripe,
width, tint, pulse and spin. Reduced motion and flash reduction stop animation.

Enemy pool count ramps pressure from 16 to 120. Friendly alpha reaches 46%
(30% with Combat clarity). ParallaxBackdrop reads the same WorldContext field
and eases tiled, boss, ambient and streamed background brightness, preserving
crossfade alpha and leaving streamed terrain and front pieces at full strength.
Calm mode holds exposure steady. Accessibility → Combat clarity additionally
dims sparse scenes and strengthens the hostile outline; it persists separately
from high contrast and colour correction.

`git diff --check` passed for tracked edits. Four new GUT checks cover live
team splitting/recovery, class materials and motion changes, backdrop response
with crossfade, and the menu/save/load path. Pending parent import, UIDs and
`tools/run_tests.sh -gselect=test_combat_clarity.gd` plus regression suites.
No Godot run or renderer capture here. Check tiny needles, skin swaps, bloom
and overlapping friendly fire on both renderers; headless material tests cannot
validate rasterized pixels or GPU cost. Density counts live hostile slots,
including shots inside the cull margin, rather than sampling screen regions.
