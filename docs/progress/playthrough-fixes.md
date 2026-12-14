# Playthrough fixes

## Done

- Typing sections in every region show a word. The ticker was empty through
  grace and dock because the banner had no listener and the queue was not the
  headline. Word tags were drawn in world space on a screen-space layer while
  lock-on zoom is 1.25, so they missed the canvas. The ticker now leads with
  the first queued word, then "TYPE TO SURVIVE". Tags are projected and clamped.
  Word pick falls through the bank so a tight letter set cannot blank a section.
- Cel Shock weaver and spinner were sliced with level 1 strip frame counts
  against single audition sprites, so only a fractional sliver was drawn. A
  count that does not divide the texture is drawn as one frame. The declared
  count stays on the entry so the skin report still flags the strip. Scene
  sprites follow the EnemyDef key.
- Capsule drops gain an extra 0.55 chance after the table misses. That roll
  uses a child of the sector rng, and the pickup is tagged so the soak bot
  neither chases nor collects it. Folding the bonus into the sector roll
  killed autopilot seed 6 (and a lower bonus killed seed 1). A lane capsule
  spawns every 3.5 s (first at 1.25 s) on the ship's row. Capsules bob, pulse,
  and draw a cyan/gold halo. Collecting one plays the existing capsule hook.
  The soak bot does not chase the lane resupply.
- `tests/assets/test_asset_wiring.gd` is the asset audit. Ability icons are
  drawn by typing carriers. Audio hooks and stage-select previews are loaded
  by path convention and counted as referenced.

- Bone Saw does not replace the laser. The recipe is beam + pierce at 1.05
  fire rate, and the sector 3/5 chips (BM PR SP BL BM) still resolve to it.
  Beams only tick while the heat gauge is cool. The gauge stores absolute
  timestamps, and a new sector starts that clock at 0, so a lock from the end
  of Iron Lattice (charge or lock-on) refuses primary fire for that whole
  timestamp into Crimson Vein. Sector start rebases the stamps, and a clock
  that is already behind the stamp starts the lockout over instead of keeping
  it. A typing segment that is still neutralising the pilot is aborted when
  the stage changes, so the dock intent cannot follow the ship into the next
  region. A gun that cannot deal damage falls back to the base shot.
- `tests/weapons/test_fusion_keeps_firing.gd` forms every recipe, including
  Bone Saw and that chip row, and checks damage before and after a sector
  change and a heat snapshot.

## Left

- Orphans with no call site: biomech and lowpoly_flat auditions, the unused
  typing plates/badges/frames, and `palette.gdshaderinc`.

## Failed

- Parking the guaranteed capsule on the right edge made soak seeds 5 (level 2),
  1 (level 3) and 3/7 (level 5) fly into the boss. Spawning it ahead of the
  ship, and keeping it out of the bot's chase target, fixed that.
