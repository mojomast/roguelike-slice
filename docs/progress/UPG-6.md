# UPG-6 progress: Bank Shot rule-bender (shot_bounces)

## Done
- **New rule key** `shot_bounces` in `RuleSet.DEFAULTS`, default `0` (off). It is
  an additive int key, so `bank_shot.tres` compiles `0 + 2 = 2`.
- **Per-bullet bounce budget** in `BulletPool` (`bounces` packed array, copied on
  swap-remove and reset on spawn).
- **Edge reflection** in `BulletField.step`: when `shot_bounces > 0`, a
  **player** bullet that crosses the top/bottom of `play_bounds` is moved back
  inside and its vertical velocity is flipped, spending one bounce. Enemy bullets
  are never touched. Left/right culling and lifetime expiry are unchanged. With
  `shot_bounces == 0` the loop skips the bounce path entirely (classic behaviour).
  Rules come from an explicit `BulletField.rules` (tests) or, in the game, the
  owning `GameWorld` context (`ctx.rules`); no hard node path.
- **Card** `data/upgrades/bank_shot.tres`: id `bank_shot`, Uncommon, no tags (in
  particular **not** `weapon`), `shot_bounces = 2`, `damage_mult = 0.9`, glyph
  `BS`.
- **Art alias** `card_icon_bank_shot -> mut_ricochet`, inserted directly after the
  `card_icon_bounce_cursor` line in `data/art/level1_keys.tres` (reuses an
  existing level-1 image).
- **Tests** `tests/upgrades/test_bank_shot.gd` with exactly the named functions:
  - `test_bank_shot_default_off`
  - `test_player_shots_bounce_off_top_and_bottom`
  - `test_bounce_count_is_limited`

## Test results (commands I ran)
- `timeout 600 tools/run_tests.sh -gselect=test_bank_shot.gd`
  -> 1 script, **3 tests, 3 passing**, 14 asserts.
- `timeout 900 tools/run_tests.sh` (final state, card Uncommon)
  -> 107 scripts, 397 tests, **395 passing, 1 failing**, 1 pending,
  9186/9187 asserts.
  - Only failure: `tests/upgrades/test_upgrades_b11.gd::
    test_new_cards_are_draftable` ("hot_wire appears in draft offers", line 54).
  - See the blocker below. Everything else, including the sim/autopilot seeds and
    the level-1 art contract, is green.

## Blocker (read-only test, out of lease)
`tests/upgrades/test_upgrades_b11.gd` is owned by UPG-3 and only checks that its
three cards (rare `hot_wire` included) appear somewhere in 200 seeded 3-card
offers. Drafting is weighted by rarity (`UpgradeRegistry._draw` ->
`SeededRng.weighted_pick`), so adding **any** card changes every threshold. At
Uncommon weight (3) the fixed 200 seeds no longer land on `hot_wire`'s one-unit
window; this is RNG alignment, not a gameplay bug.

Evidence (each run with the same other files):
- remove `data/upgrades/bank_shot.tres` -> `test_upgrades_b11.gd` 3/3 passes;
- keep it as Rare (weight 1) or Common (weight 6) -> whole suite green
  (396 passing, 1 pending);
- keep it **Uncommon** (weight 3, as specified) -> the one `hot_wire` assert fails.

I did not edit, skip or weaken the test (read-only rule). The card stays Uncommon
per spec. A follow-up that owns `tests/upgrades/test_upgrades_b11.gd` should widen
the seed range (e.g. 1000) or assert draftability via a direct weighted draw so
the check stops depending on an exact RNG alignment.

## Left
- Resolve the out-of-lease UPG-3 draftability test above (widen seeds). No UPG-6
  code or data change is needed for it.

## Assumptions
- The play area for banking is `BulletField.play_bounds`, default
  `Rect2(0, 0, 1280, 720)`, matching `WorldContext.bounds`. Tests set it to a
  short strip so a reflection cycle fits inside the shot lifetime.
- "Reflect instead of leaving" reflects at the edge and clamps the overshoot back
  inside, so a shot never spends a bounce while already gone.
- `damage_mult = 0.9` is a multiplicative rule key, giving `1.0 * 0.9`.
- The card is non-stackable like most shipped cards.
