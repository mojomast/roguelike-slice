# BB-rail-weapons — weapon continuity and rail presentation

Contract: own `src/rearview/`, weapon adapters under `src/weapons/` when needed,
`data/rearview/`, `tests/rearview/test_rail_weapons.gd`, existing authored
`tests/rearview/test_campaign_tunnels.gd`, `tests/rearview/test_rail_presentation.gd`,
ARCHITECTURE.md, BACKLOG.md and this note.
Use the real loadout, fire rate, damage and pattern data. Projectiles travel
through rail space; beams stop, rails pierce, chains hop, missiles home and
ripples expand. Preserve fusion/weave identity, options, charge, slot swap,
Left Alt focus and state restoration. No unrelated side-view retuning.

Presentation: separate scenery/actors/weapons renderers, coherent perspective,
obstacle silhouettes matching collision, attack tells, contact bursts, readable
friendly and hostile fire. Tests cover live equipped rules, firing cadence,
range/penetration, collision, deterministic swaps and bounded effects. Run the
rearview and touched subsystem suites, export smoke, record contrasting builds
in the actual campaign. Review by a separate worker before push to draft #573.

Enemy/obstacle work: each authored target has health in data/rearview/combat.json,
centralized damage/hit/kill effects, and windups end when its hull is destroyed.
Gates have hollow collision frames and pylons use their tall painted extent.
The actor renderer uses projected rear faces, banking, region textures and
bounded bursts. Ship drawing now matches its collision projection instead of
adding an arbitrary 85-pixel vertical displacement. Sight lead is unchanged.

Integration: replaced the legacy fixed-rate cyan ray with RailWeapons. Active
ticks advance the native rail pools after actor movement, before hull contacts.
The renderer consumes authored projectile sprites, VFX colors, oriented ripple
rings, tapered beam ribbons, homing rounds and chain paths. An elevated camera
separates the projected hull from the sight, using one projection for gameplay
and all scenery. Local charge clears on pause; pools close on abort/return/tree
exit. Existing rack swaps use their existing signal and keep the selected gun.

Independent geometry review found depth/corner mismatches on obstacles and a
held-parry bot regression. Corrected render front/back planes to shared bounds,
used four box faces for gate contact, added corner/depth regression assertions,
and made the bot pulse parry only when a reflectable shot is in reach.

First integrated rearview run: 38/38 tests, 5,197 assertions, no failures.
Earlier scenery run exposed float32 boundary rounding; its author fixed the
assertion tolerance. Render comparison and final checks remain in progress.

Normal-start seed-7 campaign smoke with the real adapter returned alive from
all five sections (remaining aggregate lives reported by GameWorld: 6, 6, 7,
7, 7). Both legacy and new themed typing segments were observed before entry.
Six controlled-loadout screenshots ran without script errors. The screenshots
exposed excessive near-camera beam bloom; bounded the halo while retaining
perspective taper and the authored laser/rail colors. An audio parity follow-up
restores VfxDef sound hooks for weapons whose WeaponDef.sound is empty.

## Final implementation and verification

Independent runtime review identified lethal-hit payload loss, collider-edge
splash, budget-consumed contacts, outer option culling, duplicate swap bonuses,
steered missile fragment geometry and missing base statuses. All were corrected
with differential or boundary regressions. Native weave chains now follow the
side implementation's revisit policy. ACTIVE-to-EXIT clears held effects on
the first exit frame. The final independent review approves the requested scope
in `BB-rail-weapon-review.md`.

Presentation now uses the **actual WeaveBatch shader**, WeaveStrokes and
WeaveSigils, with each projectile's immutable resolved look. The cockpit sits
above that batch. Authored flipbook timing is preserved; expired flipbooks do
not restart. Missile trails store bounded curved histories with unique pool
serials and survive impact for their authored fade time.

Verification on Godot 4.8-stable:

- Earlier full-tree snapshot: **2,450 passed, zero failed, four existing
  pending**, 132,549 assertions. This predates the audio/review follow-ups.
- Final affected/adjacent suites (`rearview`, `weapons`, `skins`, `audio`,
  `vfx`): **584 passed, zero failed**, 24,383 assertions across 140 scripts.
  This includes 28 weapon tests, the actual exit-boundary test and two trail
  lifecycle tests. No parse errors or ignored test scripts in this final run.
- One intermediate regression fixture omitted `FusionPayloads.configure`'s
  fourth argument. GUT skipped that file despite returning exit 0. Corrected
  the fixture, checked collection explicitly, and reran the complete 28-test
  weapon file before the final five-folder run. That skipped run is not proof.
- Final normal-start seed-7 simulations returned alive through all five
  campaign tunnels, after both legacy/themed typing, with 6/6/7/7/7 lives.
- Linux release exported and passed an 8,000-tick Iron Lattice headless smoke.
- Encoded showcase verified: 32.07 seconds, H.264/AAC, 960×540 at 30 fps;
  six firing families plus Plasma Fan and Glacier Needle, with actual tunnel
  footage confirmed in decoded frames. Audio peak -3.8 dBFS, mean -21.8 dBFS.
- The full run retains shutdown diagnostics for 112 instances/11 resources;
  targeted runs retain 2/1, matching the integration baseline.

Delivery stays on `gameplay/bullet-ballet`, draft PR #573. CI and final encoded
capture verification are recorded in the PR update. Controlled-loadout footage
is labeled as a showcase; the normal-start simulations above use normal play.

The full 2D particle/distortion graph and power-held option-formation cycling
are not replayed by this rail adapter. Perspective mapping and aggregate-health
leech behavior are documented in `BB-rail-runtime.md`; this is shared weapon
data/composition and visual-identity continuity, not pixel-identical rendering.
