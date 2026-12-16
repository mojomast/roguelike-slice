# WI-RAIL-EXPANSION — rail adapter handoff

Author Astra, branch `astra/wi-finish-rail`. Lease: finish_contract.md;
checks: expansion_contract.md §7 P2. Independent review pending.

## Integration requests

- Parent: `src/rearview/rail_weapon_motion.gd` is outside this lease. For
  immutable missile/ripple/fragment ownership please authorize that file or
  wrap the per-record match in `step` with `r.motion_launch = p.launch` then
  `r.motion_launch = {}` after the match. The rail pool stamps `p.launch`
  at actual fire, and fragment spawns inherit `motion_launch`. Do not infer the
  owner from current slot/position. Ordinary bullets already use the native
  attributed-contact branch. Motion hook still required for missiles/ripples.
- Lifecycle: please retain `executor.fire_main()`, `consumes_charge()`,
  `release_charge(payload, allowed)` and `set_fire_damage()` for both spaces.
  Rail will notify augment fire via `fire_main()` at ordinary shot cadence;
  charge consumption must cover contextual augments too. Please publish any
  required change. No shared ArchetypeSpace edits needed.
- Modifier: `RailWeapons.hurt` accepts an optional last `launch: Dictionary`
  (after `depth`), the `WeaponContactFacts.launch` schema. Please publish the
  immutable layer lethal dispatch signature needed at that boundary. Parent
  must coordinate the launch-plan field and any layer worker signature changes.

## First verification

All eight P2 names and one additional real Chrono replay check passed: **9/9,
94 assertions**, `/tmp/opencode/wi-rail-target.log`. Original first pair
**10/10, 122 assertions**, `wi-rail-proof.log`. Complete rearview folder
**79/79, 6,396 assertions across 13 scripts** in 19.666s, `wi-rail-full.log`.
Godot 4.8 headless, isolated XDG_DATA_HOME, tools/run_tests.sh. No parse,
compile, script or load errors. Existing shutdown diagnostic: two ObjectDB
instances, one resource still in use. No rendered/CI acceptance claimed.

The active adapter implements all pinned operations. Hostiles use monotonic
campaign ids in a rack-tick namespace, not dense slots. Rail graze marking is
on the non-contact branch after collision resolution and drains next tick.
Native sphere/segment queries preserve vertical separation and weakpoint rules.
Health clamps to the tunnel's starting capacity. Hull dash uses the existing
active tick and CombatFeel constants. The shared executor drives constructs,
orbit capture/release and echo pool lifetimes. Actual launch-slot callbacks
cover ordinary delayed patterns, beams, chains, rail and archetype shots.
Catalog admission, P3, contextual intent implementation in shared behaviours,
modifier dispatch, platform CI and independent review are separate gates.
