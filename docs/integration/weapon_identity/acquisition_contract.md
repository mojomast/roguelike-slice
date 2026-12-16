# WI-ACQUIRE — regular, visible weapon access

Owner request 2026-12-16: the catalog exists but players mostly see Double/Laser.
The remedy must reach real campaign starts and repeated opportunities, not only
increase rarity weights or put more disconnected definitions in the catalog.

## Behaviour

1. A fresh normal campaign offers three distinct base-weapon choices before the
   first fight, with a clear immediate-equip action and A/B destination. Keep
   the standard gun is an explicit option; resuming never repeats the offer.
2. Each later sector's normal draft includes an eligible weapon acquisition
   when any remain. Preserve Mirror/Solar proof offers and ordinary upgrade
   choices. Selection uses a private seed/salt; it cannot consume spawn, route
   or existing draft RNG merely to display a preview. Repeated offers prefer
   identities not already held by the chosen slot and rotate across seeds.
3. Cover all shipped primary WeaponDefs and missile variants, including guns
   with no existing card. Only executable archetypes are eligible; queued
   definitions stay out until their runtime support lands.
4. Distinguish an actual acquired gun from a stat/modifier card tagged weapon.
   Show the resulting weapon name, role and how it equips. No extra purchase
   is required after the player explicitly chooses **Equip**.
5. Use real WeaponBuild/Rack ownership and valid snapshot data; never leave a
   save referring to a generated UpgradeDef that UpgradeRegistry cannot load.
   Power purchases, Fusion absorption, swaps and post-tunnel continuity retain
   their production contracts. Lab uses the same catalog/equipment semantics.

## WI-ACQUIRE · DeepSeek Flash — independent first package

Own new files and UIDs:
`src/run/weapon_acquisition.gd`, `src/run/weapon_offer_catalog.gd`,
`src/ui/weapon_offer_panel.gd`,
`tests/run/test_weapon_acquisition.gd`,
`tests/ui/test_weapon_offer_panel.gd`,
`docs/progress/WI-ACQUIRE.md`.

Inspect existing definitions first. Build a stable sorted catalog and pure
seeded offer policy; panel emits selection and slot intents. Do not mutate
RunState/WeaponBuild in the policy. Publish a direct API and exact integration
proposal, including persisted equipment representation, in the progress note.
No src/core, run_variety, WeaponBuild/Rack/System, existing UI or existing test
edits: WI-RUNTIME currently owns those. Additional data files require a named
lease before creation. Parent integrates the live start/draft/equip hooks
after runtime handoff under WI-ACCESS and records required schema changes.

Named checks: every shipped WeaponDef catalogued in the appropriate category;
three unique opening choices reproducible by seed; fixed small seed batch sees
more than default Double/Laser; equipped/banished/unknown choices handled;
offer preview does not consume caller RNG or mutate run; distinct primary and
secondary handling; panel shows real names and destination, keyboard/pad focus
and explicit keep/skip. Integration acceptance additionally requires a real
fresh campaign with immediate output, later actual offer, save/load and tunnel
return with the chosen equipment. Pure policy tests alone do not meet it.

Frozen baseline remains unchanged. Record new-run balance as a paired followup
measurement after live integration; do not retune enemies in this package.
