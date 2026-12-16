# WI-CAMPAIGN — acquisition path (869df1c9)

RunController `_on_sector_finished` returns before `_open_draft` after the
fifth sector; `_on_endless_tick` opens **shops only**, and RunMeta `_shop_pool`
excludes every `archetype_id` (base and evolution). Thus there are exactly FOUR
identity/evolution picks total; **zero** discretionary draft picks if the goal
is two evolved identities. Opening/recurring weapon choices equip guns only.
If P5 requires a separate explicit modifier card, this must come from a shop
or an additional production pick. Only Mirror and Graviton have a non-
transformation branch each; other evolutions require explicit transformation
selection. **Seed 40 has the four-pick path in live play.** In the initial
pilot: first offer Helix, sector 1 Mirror Engine A, sector 2 Parallax Choir
A, sector 3 Graviton Well B, sector 4 Perihelion Engine B. `--candidates`
checks seeded recipes only; no candidate modifies the running campaign.

Parent: observed a separate Continue defect on initial seed 40 pilot (no
shop purchase; A through sector 2, B sectors 3–5). After losing the last life
in sector 5, `_accept_continue` → `_begin_sector` → `begin_sector` →
`apply_rules` → `Hitbox.set_radius` line 46 calls physics `shape_set_data`
with a null shape. Repro trace: /tmp/opencode/wi-campaign-40.log (initial
pilot, timed out after this failure). Acceptance rejects Continue entirely.
Earlier exploratory seed 4 confirms that accepting a new primary on B before
draft 4 removes its identity; ordinary exclusive-main power purchases can also
replace an equipped identity. Keep is a strategic choice.

## Reproduction

Use Godot 4.8-stable and a clean standard campaign profile:

```sh
export GODOT=/tmp/opencode/g48/Godot_v4.8-stable_linux.x86_64
export XDG_DATA_HOME=/tmp/opencode/wi-campaign-user
tools/run_tests.sh -gselect=test_uninterrupted_evolved_campaign.gd
"$GODOT" --headless --path . -s res://tools/weapon_identity_campaign_acceptance.gd -- --seed=40
```

The integration test and tool share the same driver. `--candidates` instead
lists seeds whose `BuildRecipe.gun_recipe` family candidates and third draft
rotation merit checking; it is not the proof. Driver uses real main, disables
its automatic callbacks and owns the fixed 60 Hz world/controller clock per
the baseline. Normal options, read-only profile, no tutorial. It operates the
weapon panel, draft picker, map and shop through actual available options.
`Autopilot` movement, power and fire decisions are augmented with player intents
for parry, Overdrive and slot swap. The game disables charge for bot sources;
a 100-frame manual hold and one release at the beginning of sector 2 use the
normal charge-input path. The live typing and rail pilots own their sections.
On sector 5 tunnel exit write and load a separate user snapshot. Keep playing
the original run, then return to title and actually resume the loaded snapshot.

Reports `WI [driver iteration, one-based sector, event, ...]` lines and JSON.
Side accepted amount follows the baseline's observation of live Health damage
including descendant boss health (not effective HP, can include overkill).
Rail counts positive changes in flight.damage_total. Timing is headless
`world.step` only. Seed and pilot differ from the frozen general autoplay
baseline; this does not justify difficulty changes. Human play, listening,
rendered verification, independent review and CI are separate.

## Completed campaign evidence — seed 40

The revised pilot cleared all five sectors, no Continue, no retries or
load during play. From the completed GUT run in `/tmp/opencode/wi-campaign-b.log`:

|Driver iteration|Action and outcome|
|---:|---|
|0|Opening Double / Split Beam / **Helix**; equip Helix A. Ordinary power purchases allowed until first identity.|
|3455|Real track fork locks at player y=483.77, option index 2. All five tunnel flights report upper_reef on return.|
|15121|Keep over Ripple; Void Anchors / **Mirror Engine** / Fifth Option → A.|
|15123|Route c1_r0, shop: buy Twin Cursor (368 → 346 scrap). Seed 40's A recipe is boomerang/chain/shock/mark. Capsule progression selects movement and trigger, Twin Cursor also maps to recipe mark.|
|15225|After one dedicated 100-tick hold and release, swap A → B.|
|26668|Take Rear Guard B. Thunder Cathedral / Solar Lance / **Parallax Choir** → parked A (movement + trigger selected).|
|39693|Keep over Missile Photon. Hemostasis / **Graviton Well** / Glass Cannon → B.|
|57343|Keep over Scatter. Essence Amp / Singularity Driver / **Perihelion Engine** → B (movement + element selected from the beam/homing/freeze/split B recipe and live inventory).|
|57345, 57373|Swap B → A → B with both evolutions installed. Cross sector 5 tunnel, save and read separate disk snapshot.|
|74071|Kill Forge Core; original run reaches campaign clear. After victory resume the snapshot at sector 5.|

Four routes: c1_r0, c2_r0, c3_r0, c4_r0. Three accepted reflection facts,
one charge release, 171 completed typing words, five tunnel returns, three
swaps. 74,220 world steps; 74,234 driver iteration index at stop. 6 deaths,
2 lives left, score 1,840,057. Side Health accepted amount 7,435.312245;
rail accepted delta 820.935164. All ten bosses killed (observed damage,
summed for repeated names): Gatekeeper twice 299.158309, Core Warden
354.408, Dreadnought 566.352471, Clot Colossus 164.077921, Heart of the
Vein 653.299942, Windup Giant 170.997661, Ink Tyrant 594.757200, Hive
Guardian 146.341066, Forge Core 538.845649.

**Parent follow-up:** the first victory's broader diagnostic comparing all
families failed after restore. Live B showed delivery/movement/element/**trigger**,
immediate resumed B showed delivery/movement/element. The extra trigger is
not a prerequisite for Perihelion Engine. Investigate live inventory/cache vs
`BuildFamilySelection.plan` reconstruction; do not claim exact transient family
parity. Both guns, identities and evolutions survived. The named test now checks
all required families explicitly plus card IDs and active slot, not equality of
every incidental family. Original campaign and diagnostic failure recorded
separately from the final rerun.

## Final verification (Godot 4.8 headless, GUT, 2026-12-16)

`tools/run_tests.sh -gselect=test_uninterrupted_evolved_campaign.gd` using
the environment above, test
`test_uninterrupted_campaign_acquires_two_evolved_archetypes_through_route_tunnel_boss`:

- Authored campaign commit `bbe35360`: **1 script, 1/1 passed, 36 assertions**,
  663.082 s, exit 0 (`/tmp/opencode/wi-campaign-final.log`).
- After parent-authorized cherry-picks `ce3b46a9`, `80c1562d`, `60d1bb3b`:
  **1 script, 1/1 passed, 36 assertions**, 438.545 s, exit 0
  (`/tmp/opencode/wi-campaign-integrated.log`). No script/parse errors; the
  shutdown warning about two leaked objects and one resource remains.

The integrated run reproduced the same selected cards and outcome, including
side and rail damage, bosses, physical route, score, deaths and live controls.
Unselected alternatives changed: draft 1 offered `family_excess_to_delayed`
instead of Fifth Option; draft 3 offered `family_reflect_to_charge` instead
of Glass Cannon; draft 4 offered `combo_keeper` instead of Essence Amp.
Tunnel returns occurred at iterations 9086, 21489, 33060, 48207, 65888;
both evolved builds crossed the fifth tunnel. Actual resumed index 4 (sector 5),
active slot 1, saved and resumed cards match: A `archetype_mirror_engine`,
`twin_cursor`, `archetype_mirror_engine_parallax_choir`; B
`archetype_graviton_well`, `archetype_graviton_well_perihelion_engine`.
The incidental trigger discrepancy described above persists; the required
movement/trigger on A and movement/element on B survive. No acquisition
blocker remains for this path. Parent should take the two campaign author
commits only, not the intervening production cherry-picks.
