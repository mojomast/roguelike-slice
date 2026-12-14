# DUAL-LOADOUT

Two weapon builds plus seeded run variety, on top of the weave.

## Done

- `WeaponRack` holds slot A and slot B. Each slot stores upgrades, fusion
  essences and weave mod banks. Tab / L3 swaps them (0.45s cooldown, absorb
  flash, `power_up` pitched up). The next woven volley uses element boost 1.65.
- Drafts default to the active slot. Tab / L3 on the draft screen picks the
  other slot. Autopilot never swaps and keeps drafting into A.
- Snapshots stay version 1. Missing `weapon_slots` restores the old upgrade
  list into A and an empty B.
- Training has a SWAP step and How to Play has a Swap section, both from
  `TutorialCatalog`.
- `RunVariety` (only when `RunState.variety_seed >= 0`, which live runs set)
  rotates card showcases, a legendary rare, region and synergy weights, a
  combo-led capsule ladder, the mod queue, one variant and one featured
  pickup per sector, a fallback mutator, and a starting focus. Classic
  `roll_draft` is unchanged when `variety_seed` is -1, so the autopilot sims
  stay on their tuned roller.

## Numbers

`tests/run/test_run_variety.gd` over 50 seeds:

variety 50 seeds: cards=110 mods=9 variants=12 pickups=10 combos=14 ladders=50

Every shipped card, weave mod, endless variant and capsule type showed up.
Seeds 0 and 1 differ in ladder, focus and drafted cards. The six mods that
no card slots (`bleed_barb`, `burn_chip`, `freeze_vent`, `poison_vial`,
`split_kit`, `void_shard`) are on the per-seed queue. The twelve variants
that only lived in the endless pool spawn once per sector at t=8s.

## Left

- PR 526 is on main. This branch merges main with a normal merge. No rebase.

## Failed

- Nothing yet. The swap used to add `extra_lives` again on every flip back
  to that slot. Lives are granted once, when the card is taken.
