# WI-FREEPLAY — player-facing Weapon Lab

Requested by the owner 2026-12-16 alongside more frequent campaign weapons.
This is playable free experimentation using the production WeaponSystem, rack,
Fusion and Weave; no separate demonstration-only firing implementation.

## UX and acceptance

- Title entry **WEAPON LAB / FREEPLAY**; keyboard, mouse and pad usable controls.
- Two editable builds A/B. Choose any production WeaponDef as the primary,
  choose a missile secondary (or none), Fusion absorbed guns/infused essences,
  individual Weave layers and upgrade cards. Show descriptions and effective
  caps. Equipped combinations fire immediately after Apply, with no capsule tax.
- Archetype options come from the live runtime-supported catalog when its
  install API is handed off; never present a pending definition as operational.
- Applying edits replaces the selected slot's configuration, never mutates
  shared resources or the parked slot. Tab in play uses the real rack swap.
- Start with A=Rail and B=Arc to make comparison immediate. Controls explicitly
  separate **edit A/B** from **swap active weapon**.
- Test scenarios: durable target, small respawning group, incoming reflectable
  shots. Normal fire, F charge, Q parry, E lock-on and Tab work. Arena reset is
  repeatable and bounded. Safe mode is on by default; parry must still resolve
  through the real vulnerable contact path (do not fake reflected facts).
- Reopen setup during play; game and charge pause/cancel while the editor owns
  input. Closing dropdowns/editing must not fire, swap, restart or leave the lab.
- Exit restores title and normal campaign options. Sandbox cannot overwrite
  Continue, history, discoveries, unlocks, scores, replay or the player's build.
  Existing settings/accessibility still apply.

## Ownership — WI-FREEPLAY · DeepSeek Flash

Exclusive new files (and UIDs):

- `src/freeplay/weapon_lab_config.gd` (catalog + validated two-build config),
  `weapon_lab_session.gd` (range lifecycle with injected world/run),
  `weapon_lab_targets.gd` (bounded target scenarios),
  `weapon_lab_panel.gd` and `weapon_lab_build_editor.gd` (UI).
- `tests/freeplay/test_weapon_lab_config.gd`,
  `test_weapon_lab_session.gd`, `test_weapon_lab_panel.gd`.
- `docs/progress/WI-FREEPLAY.md` and `docs/FREEPLAY.md`.

Do not edit core/UI/WeaponBuild/WeaponSystem or any existing tests. Parent
integration owns entry/lifecycle hooks once WI-RUNTIME releases its lease.
Publish the minimal attach/configure/open/close API in the progress file early.
Prefer signals for panel intents, injected references for the owning controller;
no node paths into another subsystem or dynamic untyped method guessing.
The config may create temporary UpgradeDefs through the normal RuleSet inputs;
those are sandbox-only and are never saved as campaign upgrade ids.

Named new checks: catalog enumerates every live WeaponDef; invalid/unknown ids
fail predictably; configuration does not mutate resources or the parked slot;
two visibly different primaries execute through the real WeaponSystem and swap;
Fusion and Weave selections survive swap; resets clear transient shots and keep
selected builds; range ticks stay bounded; incoming shots can be really parried;
editor controls/focus cannot leak gameplay input. Parent adds real-main tests
for title entry, profile/snapshot isolation and return-to-campaign in WI-ACCESS.

## Shared integration — WI-ACCESS · parent coordination

After WI-RUNTIME handoff, owns only the lab/access additions in
`src/core/run_controller.gd`, `src/ui/{title_screen,meta_shell,pause_menu}.gd`,
`src/core/event_bus.gd` if a new intent is needed, `ARCHITECTURE.md`, `BACKLOG.md`
and new `tests/integration/test_weapon_lab_entry.gd` (+ UID). This lease does
not permit simultaneous edits of the runtime owner's core file.
Use the existing isolated-training lifecycle with explicit lab mode, a fresh
temporary RunState, no campaign/tunnel schedule, and production fixed ticks.
Guard every persistence path, including fusion discovery, not only end score.

Tests required before done: enter through actual title button; configure both
slots and fire/swap; reopen/apply/reset/exit twice; unchanged Continue bytes,
profile/history/leaderboard and normal campaign start after exit. Run targeted
freeplay/integration tests plus affected core, weapons, tutorial and UI suites.
Rendered UI inspection and actual human experimentation are separate evidence.
