# BOS-7: Seraph Engine end boss

## Done

- `data/bosses/seraph_engine.tres` (new): a data-only end boss built by
  `BossFactory`, not wired into any stage.
  - Core pool **384 HP** (the Dreadnought's 384 HP); points 64000.
  - Hull **384x288**, the requested end-boss footprint, with four armoured
    corner plates that leave the central core (offset `(0, 0)`, radius 30)
    reachable.
  - Three phases: **Halo** (slow rotating ring with a moving gap),
    **Wings** (`starts_below = 0.66`, sweeping aimed fans) and
    **Judgement** (`starts_below = 0.33`, dense aimed lines alternating with
    a fast spinning spiral).
  - Two destructible wing parts (`wing_top`, `wing_bottom`, 48 HP each) at
    `(0, -112)` and `(0, 112)`. Each fires its own `seraph_wings` fan, and
    destroying one clears its guns, so its fans stop. The wings do not shield
    the core (`exposes_core = false`), so the core is always reachable.
  - Entrance / retreat / death choreography follows the other bosses
    (1.4 s entrance, 1.3 s retreat, 1.8 s staged death with 9 bursts).
- `data/patterns/seraph_halo.tres` (new): 16 `enemy_round` orbs in a ring at
  95 px/s, 11 deg spin per volley and two bursts, so each slow ring rotates
  and leaves a moving gap.
- `data/patterns/seraph_wings.tres` (new): aimed five-way `enemy_violet` fan,
  64 deg spread, 200 px/s, 8 deg spin per volley (the fans sweep), two bursts
  and rank-scaled count.
- `data/patterns/seraph_judgement.tres` (new): dense aimed seven-way
  `enemy_needle` line, 24 deg spread, 330 px/s, three bursts 0.07 s apart,
  rank-scaled count.
- `tests/boss/test_seraph_engine.gd` (new): exactly the three named tests.
  - `test_seraph_engine_builds_from_def`: id/name, three phases, two wings,
    HP close to the Dreadnought, ~384x288 hull, phase pattern ids, factory
    build, reachable core and each wing's own sweeping-fan gun.
  - `test_seraph_engine_has_three_phases`: Halo/Wings/Judgement names and
    thresholds, ring/gap shape, sweeping fan shape, Judgement's dense aimed
    line plus fast spiral, and damage-driven progression that holds in Wings
    at 34% and enters Judgement below 33%.
  - `test_seraph_engine_wing_parts_are_destructible`: wings take independent
    damage, part damage never feeds the core pool, a destroyed wing stops
    firing and leaves no bullets, and the other wing survives.
- Godot generated `tests/boss/test_seraph_engine.gd.uid`; it is kept.

## Sprite key / art note

The spec's intended hull key is **`boss_seraph_engine`**. It is not in
`docs/ASSET_CONTRACT.md`, `SkinLibrary` or any art set yet, and those files
are outside this ticket's lease, so shipping it would fail
`tests/skins/test_asset_contract.gd`. The shipped `sprite_key` is the closest
existing large floating boss key, **`boss_overseer`** (a 320x320 ringed
fortress with pods, documented and present in the level art). The core uses
the required **`boss_core_warden_core`**. A later art/contract ticket should
add `boss_seraph_engine` and switch that one field in `seraph_engine.tres`;
the test deliberately does not pin the placeholder hull key.

## Test results

- `tools/run_tests.sh -gselect=test_seraph_engine.gd`: **1 script, 3/3 tests,
  63 asserts**.
- Full `tools/run_tests.sh`: **125 scripts, 451 tests, 450 passing, 1
  pre-existing pending, 0 failing, 10757 asserts**. The pending test is the
  existing HOOK-5A stage-1 splitter/lancer hold, unrelated to this data-only
  boss. The asset-contract, level-art and whole-run sim tests are green.

## Left / assumptions

- **Not wired into any stage** (per the ticket; a later ticket places it).
- `boss_overseer` is the placeholder hull art key until the contract gains
  `boss_seraph_engine`; the core key is final.
- The lease allowed only three new pattern files, so Judgement's "fast spiral"
  half reuses the existing `dread_finale` pattern (235 px/s spinning ring,
  19 deg per volley) rather than a new `seraph_*` spiral file.
- `BossBrain` is hp-threshold driven and has no data field for "phase starts
  when a part dies", so the visible rule today is Judgement at **33% HP**.
  The wings are independently destructible whenever they are shot, but their
  destruction alone does not force Judgement early. Adding that trigger would
  need a `BossPhaseDef`/`BossBrain` ticket outside this lease.
- Wing parts do not shield the core; the spec only asks that they be
  destructible and that their own fans stop.
