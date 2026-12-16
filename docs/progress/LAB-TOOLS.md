# LAB-TOOLS — interactive sandbox controls

User request: randomize the free-mode weapon while locking selected components,
see damage numbers on enemies, and choose enemies to spawn. Base `e0a3ffb9`,
branch `astra/lab-tools`; prior identity delivery is PR #577.

## Contract before implementation

- Randomize changes only the edited A/B draft, then Apply equips it. Each of the
  eight component rows has an independent randomization lock. Locks are per slot
  and survive closing/reopening this lab editor. Manual changes remain possible.
  A locked evolution also constrains compatible identity/family choices. Rolls
  use a private seeded stream, preserve locked values exactly, validate through
  production config policy, and never mutate installed builds/shared resources.
- Floating damage numbers are enabled by default in the lab, from accepted
  Health damage signals, above real enemies. Rapid hits can aggregate briefly.
  A bounded reused display pool supports fractional damage, lethal hits,
  reduced motion, toggling, reset and clean detach. No fabricated damage events.
- Editor range controls select a production enemy, amount (1/3/5) and stationary
  or normal behavior, then spawn it. Manual spawning uses an empty range scenario
  and bounded production entities; Clear removes manual enemies and their shots.
  Paused editor input never leaks into play; status reports caps/refusals.
- Preserve campaign isolation, two-slot Apply/swap semantics and accessibility.

## Exclusive leases

### Randomizer worker

Own new `src/freeplay/weapon_lab_randomizer.gd` and UID, new
`tests/freeplay/test_weapon_lab_randomizer.gd` and UID, and
`docs/progress/LAB-RANDOMIZER.md`. Pure API:
`WeaponLabRandomizer.roll(source: WeaponLabConfig.BuildConfig,
locked_fields: Dictionary, rng: SeededRng) -> WeaponLabConfig.BuildConfig`.
Keys match editor fields: primary, missile, absorbed, infused, weave, upgrades,
archetype, evolution. The source is read-only; bounded search returns a valid
changed copy when possible, otherwise an unchanged copy. Test each lock, all
locks, deterministic sequences, evolved prerequisites, caps and source isolation.

### Range worker

Own `src/freeplay/weapon_lab_targets.gd` only for an empty scenario; new
`src/freeplay/weapon_lab_spawner.gd`, `weapon_lab_damage_numbers.gd` and UIDs;
new `tests/freeplay/test_weapon_lab_spawn_damage.gd` and UID; and
`docs/progress/LAB-RANGE.md`.

`WeaponLabSpawner`: static `catalog() -> Array[Dictionary]` (id, display_name),
`setup(world: GameWorld)`, `spawn(id: StringName, count: int, stationary: bool)
-> int`, `tick(dt: float)`, `clear()`, `live_count() -> int`, `MAX_ENEMIES`.
Use real definitions/EnemyFactory via world spawn, deterministic placements,
normal HP, bounded descendants and correct cleanup; no shared resource mutation.

`WeaponLabDamageNumbers` is a Node2D parented to the world: `watch_world(world)`,
`tick(dt)`, `clear()`, `set_enabled(bool)`, `detach()`. Observe real Health
signals before attacks; ignore player/refused hits; no per-hit nodes. Provide
bounded inspectable records for tests. The parent session wires lifetime and
ticks. Existing standalone target behavior/tests remain compatible.

### Parent UI/integration

Own `src/freeplay/weapon_lab_{panel,build_editor,session}.gd`, new
`src/freeplay/weapon_lab_range_controls.gd` and UID; new
`tests/freeplay/test_weapon_lab_tools_ui.gd`,
`tests/integration/test_weapon_lab_tools.gd` and UIDs; `BACKLOG.md`,
`ARCHITECTURE.md`, `docs/FREEPLAY.md`, this note, and optional small rendered
evidence in `docs/integration/weapon_identity/evidence/lab-tools*` + imports.
Compose controls in the existing detail area, preserving readable layout and
keyboard/mouse/gamepad focus. Run named tests plus freeplay/integration folders,
inspect actual rendered editor and floating numbers, then deliver a focused PR.
Existing tests stay read-only. All-Astra author verification is not independent
different-model review.

## Progress

Randomizer delivered as `dc9d84bc`: 10/10 targeted tests (448 assertions),
45/45 freeplay checks (7,555 assertions) in its isolated tree. Range backend
delivered as `ba1f5531`: 9/9 targeted tests (619 assertions), 44/44 freeplay
checks (7,726 assertions) in its isolated tree. All 87 production enemy types
are selectable; the manual cap is 12 including descendants.

Parent editor locks, randomize control, range UI, session lifetime and new
UI/real-main tests are integrated. Rolls remain pending and locks are per A/B
slot. The detail column contains an enemy dropdown, count/movement/spawn/clear
and damage controls. An early parent test incorrectly treated the reusable
32-slot display pool as an active-only array; it now checks `live_count()` and
proves real weapon hits create live numbers and toggling off retires them.
No existing test was edited.

## Verification and rendered evidence

- Parent freeplay + complete integration folders: **182/182 tests, 9,774
  assertions across 33 scripts**, fresh profile, 257.642 s. Includes the prior
  uninterrupted campaign, save restoration, six demos and persistence guards.
- Final UI layout/popup/feedback refinements: **4/4, 67 assertions**, 1.086 s.
- Godot import and both runs have no script/parse/compile/load or ignored-script
  diagnostics. Existing shutdown ObjectDB/resource diagnostics remain.
- 1280x720 Compatibility/Xvfb capture entered through the title keyboard path,
  locked the primary, randomized the pending build, opened the enemy picker,
  spawned three Weavers, closed the editor and fired the real equipped Rail.
  The shot killed one Weaver and produced a visible **10.0** damage number;
  two manual enemies remained. Parent inspected the editor, popup and combat
  images. All controls fit the viewport. Randomization feedback is directly
  under its button, rather than below the scrolling build details.
- Small images: `docs/integration/weapon_identity/evidence/lab-tools-editor.webp`
  and `lab-tools-damage.webp`. Full local PNGs are in `build/wi-captures/`.

Commands and logs (pinned engine via `$GODOT`):

```sh
XDG_DATA_HOME=/tmp/opencode/lab-tools-user tools/run_tests.sh -gdir=res://tests/freeplay,res://tests/integration -gexit
XDG_DATA_HOME=/tmp/opencode/lab-tools-user tools/run_tests.sh -gselect=test_weapon_lab_tools_ui.gd -gexit
XDG_DATA_HOME=/tmp/opencode/lab-tools-render-user LP_NUM_THREADS=8 xvfb-run -a "$GODOT" --path . --audio-driver Dummy --rendering-method gl_compatibility --resolution 1280x720 --script /tmp/opencode/lab-tools-capture.gd -- --skip-intro
```

Logs: `/tmp/opencode/lab-tools-{integration,ui-final,capture-final,import}.log`.
CI and independent review remain separate delivery gates. This branch follows
the unmerged PR #577; the lab-specific change starts after `e0a3ffb9`.
