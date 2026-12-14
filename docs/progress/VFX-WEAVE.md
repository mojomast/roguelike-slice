# VFX-WEAVE — contract

Own `src/vfx/weave/*.gd`, the VFX bus hookup in `src/vfx/vfx_bus.gd`,
`assets/vfx/shaders/weave*.gdshader`, `data/vfx/weave/*`, the VFX gallery
`tools/vfx_weave*`, `tests/vfx/test_weave_fx.gd`, their UIDs and this note.
No changes to loadouts, weapons, simulation, skins, enemy bullets or save formats.

Done when live player fire uses composable shot geometry, motion cues,
element materials and impact signatures, including all named builds and
reactions. Keep the drawing below enemy bullets; support reduced motion,
flash reduction, colour/contrast aids, gore and adjustable FX intensity.
Use bounded pooled bursts, a fixed batch and load shedding. Capture the
gallery and report measured performance separately from the web 60 Hz goal.

Checks: `test_weave_fx.gd` (catalogue coverage and distinct render output,
live events, accessibility, random stack budget stress), `tests/vfx/`,
`test_weave.gd`, Compatibility capture and Web release smoke.

## Implementation

Started on WEAVE-1 at `eb421f0`; merged `main` normally after #526 landed.
`WeaveLook` joins the current gun and layers with the named combo and recipe.
`WeaveStrokes` builds the shot in velocity space. `weave.gdshader` deforms
one two-colour field using the combined element mask (local heat/warp,
not a full-screen distortion pass). `WeaveSigils` and `WeaveRecipes` draw
the 59 distinct signatures. Reaction and recipe `singularity` are different.

- **Pattern:** spread fins, beam lance, burst dashes, orbit satellite, mine
  brackets, boomerang chevron, helix braid and wave fronts.
- **Behavior:** pierce streak, ricochet sparks, homing curl, split shards,
  element-shaped chain, return hook, phase shimmer and forked tips.
- **Element:** burn embers, shock breaks, freeze facets, poison droplets,
  bleed cuts/spatter and a void lens. Burn + poison keeps both neon endpoints;
  freeze puts crystals along links and shock displaces their path.
- **Trigger:** radial blast, spawn fan, lightning, leech tether, mark reticle,
  nova rings, contracting spiral and swarm.
- **F8** or the pause button cycles Full / Low / Off in `user://weapon_fx.cfg`.
  Off restores the existing effects. Reduced motion or reduced flashing holds
  the animation phase and suppresses new muzzle flashes and loose particles.
  Enemy rounds stay in BulletField above the weave.
- One fixed MultiMesh: 512 primitives for shots and 1,024 reserved for
  signatures. The 32 pooled emitters share 160 burst particles. Slow frames,
  crowded pools and accessibility options shed secondary detail.

## Integration limits

Events announce fire, weave, fusion, damage and death, but not projectile
positions or individual reaction origins. To keep weapon/loadout code untouched,
`WeavePlayback` is a read-only adapter over the presenter's active world and
the sim's pooled slots. It makes no targeting queries and writes no gameplay
state. This is an exception to the usual signal-only boundary. Launch ticks
distinguish shared bullet definitions; split children inherit by contact
position when the parent is still identifiable. Simultaneous reactions use
confirmed IDs and contacts in pool order. Reuse between render frames can lose
a contact or assign the current gun. A future weapons-owned presentation
snapshot with source IDs and impact positions would remove that ambiguity.

## Checks and reproduction

`bash tools/run_tests.sh -gdir=res://tests/vfx` passed 152 tests, including
12 new contracts. The random test runs 360 frames at the 48-projectile limit
and checks particle accounting, emitter saturation, batch overflow and drawn
signature counts. `-gselect=test_weave.gd` passed 19 tests. Static site:
7 extraction tests, build and size guard passed. Web release exported within
the 100 MiB limit. Hosted CI and hardware-accelerated Web performance are
separate checks; headless CPU timings do not establish 60 FPS.

```sh
godot --path . --rendering-method gl_compatibility --write-movie captures/weave.avi --fixed-fps 30 --quit-after 720 res://tools/vfx_weave.tscn
godot --path . --headless res://tools/vfx_weave.tscn -- --stress
godot --path . -- --autoplay --film --seed=7 --level=level_1 --weave=combustor
godot --path . -- --autoplay --film --seed=7 --level=level_3 --weave=shatterglass
```

The gallery enlarges the live primitives and slows the impact envelope.
Stress measures building and submitting 48 moving shots plus a saturated
emitter pool after 60 warm-up frames, over the next 360 frames. It excludes
game simulation and other rendering work.
