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
- Capsule drops roll an extra 0.55. A lane capsule spawns every 3.5 s (first
  at 1.25 s) on the ship's row. Capsules bob, pulse, and draw a cyan/gold
  halo. Collecting one plays the existing capsule hook. The soak bot does not
  chase the lane resupply, so seeded survival stays intact.
- `tests/assets/test_asset_wiring.gd` is the asset audit. Ability icons are
  drawn by typing carriers. Audio hooks and stage-select previews are loaded
  by path convention and counted as referenced.

## Left

- Orphans with no call site: biomech and lowpoly_flat auditions, the unused
  typing plates/badges/frames, and `palette.gdshaderinc`.

## Failed

- Parking the guaranteed capsule on the right edge made soak seeds 5 (level 2),
  1 (level 3) and 3/7 (level 5) fly into the boss. Spawning it ahead of the
  ship, and keeping it out of the bot's chase target, fixed that.
