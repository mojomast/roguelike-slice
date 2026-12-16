# WI-FAMILY-RESTORE — complete acquired composition

Lease: `finish_contract.md` at `2edcc466`, `astra/wi-family-restore`.
Author handoff, not independent review.

## Before code

`IdentityCampaign` loads then deletes `user://identity_campaign_test.json`.
The helper's file is absent. `/tmp/opencode/wi-campaign-integrated-seed40.json`
records the fifth return with B active: rear_guard, no explicit secondary,
Graviton Well + Perihelion Engine. Both slots had delivery, movement, element,
trigger. Only B lost trigger immediately on Continue; the cards survived.

Reproduce in `test_identity_family_restore.gd` with the seeded rack, real cards,
power bar and JSON. Track acquired inputs rather than saving cached plan output.
Share draft/mod ordering between live and cold inventory inside the leased
WeaveMods / BuildFamilySelection boundary. Keep both the parked build and the
active slot's shared bar fallback distinct from explicit catalog equipment.
Check cold restore, Continue and next live resolution, old saves and changes to
one bank. Strengthen `test_uninterrupted_evolved_campaign.gd` with bounded
per-slot observations at checkpoint and Continue only. No pilot changes.

## Failure and fix

- Minimal seed-40 B repro (`/tmp/opencode/wi-family-red.log`): 17/30
  assertions passed before the fix. A real missile bar purchase supplied
  `explode:1` even though `secondary_id` was empty. Cold reconstruction omitted
  that input. The first update after Continue also started from an empty bar.
  A separate first-frame discrepancy in `freeze` copies traced to the listener
  coming online after initial upgrade notification.
- `WeaponBuild` now stores each slot's observed main rule and main/missile
  levels in the existing optional build row. Older rows default to base shot
  and no bar missile. The catalog IDs retain precedence. Continue restores the
  saved deck, active weapon levels and Fusion banks without replaying purchases.
  Bar announcements, Fusion changes, immediate equips, infusion and power loss
  update the live slot. The parked slot retains its last inputs until swap.
- `WeaveMods` resolves dedicated mods and draft copies for either local or
  live banks, then assembles both in presenter order, including eviction at
  layer caps. The controller connects the listener before upgrade publication.
  `BuildFamilySelection` checks the inventory and selection signature as well
  as revision before reusing a plan. No plans or temporary handles enter JSON.

## Verification

Godot `/tmp/opencode/g48/Godot_v4.8-stable_linux.x86_64`,
`XDG_DATA_HOME=/tmp/opencode/wi-lifecycle-user`, `bash tools/run_tests.sh`:

- `-gselect=test_identity_family_restore.gd`: **4/4, 100 assertions**, 3.971 s
  (`/tmp/opencode/wi-family-extended.log`). Includes immediate JSON and next
  live tick, parked isolation under power loss, bar primary/infusion, older
  rows, capped mod order and capsule changes with a populated cache.
- `-gdir=res://tests/weapons,res://tests/run,res://tests/core,res://tests/integration`:
  **743/743, 31,821 assertions across 169 scripts**, 202.042 s, exit 0
  (`/tmp/opencode/wi-family-folders.log`). JUnit: zero failures/skips. No script,
  parse, compile, load or GUT errors. Campaign reports six orphan WeaponCard
  buttons; shutdown reports two ObjectDB instances and one resource in use.
- Included actual seed-40 campaign: **1/1, 42 assertions** (36 original + 6),
  JUnit 139.292399 s. Both builds matched their live plans after fifth-return
  save and immediate Continue: selected IDs, signature, stack and per-ID
  element/trigger copy counts. A kept `explode:1, mark:3`; B kept `explode:1`.
  Both had delivery, movement, element and trigger. The two earned evolutions,
  three swaps, five tunnel returns, ten boss kills, zero continues, 74,220
  world steps and score 1,840,057 matched the integrated seed-40 report.
  Comparing all pre-existing report keys, only `resumed` and `steps_us` differed.

Parent integration and platform CI remain separate. No open restore blocker.
