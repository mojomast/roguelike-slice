# Weapon Lab / Freeplay

The Weapon Lab is the player-facing sandbox for experimenting with weapon
combinations using the **production** WeaponSystem, WeaponRack, FusionCore,
Weave and combat systems. It is not a separate gun simulation: what fires in
the lab is the same code and data that fires in a campaign.

## Opening and editing

Title → **WEAPON LAB** starts an isolated lab run. Two builds, **A** and **B**,
start as:

- A = **Rail** (with the stock rail weave bind)
- B = **Arc** (with the stock arc weave bind)

While flying, pause with **Esc**, choose **Edit Build**, then **Apply** to
resume with the edited build. Exit Lab returns to the title. Campaign Continue
data, profile, history, replay and bestiary records stay isolated from the lab.

The editor has two distinct ideas:

- **EDIT A [1] / EDIT B [2]** (or pad **Y**) chooses which build you are
  editing. This never swaps the active gun.
- **SWAP ACTIVE [Tab]** or Tab in play performs the real WeaponRack swap. While
  the editor is open, Tab only moves focus and never swaps.

Each build can be configured with:

- **PRIMARY**: any live production `WeaponDef` from `WeaponLibrary`.
- **MISSILE**: any live missile-kind `WeaponDef`, or **None**.
- **FUSED GUNS** (Fusion absorbed): production WeaponDefs melted into the core;
  their essences ride on hits. The cap follows the effective `fusion_slots`
  rule (default 2; Fusion Reactor cards raise it).
- **ESSENCES** (infused): live `EssenceDef` ids, capped at 2 (the production
  `FusionCore.MAX_INFUSED`).
- **WEAVE LAYERS**: individual live `LayerDef` ids added on top of the layers
  supplied by the primary, absorbed guns, infused essences and missile. Kind
  caps are pattern 2, behavior 4, element 3, trigger 3; each layer also has a
  stack cap shown in the picker.
- **UPGRADE CARDS**: production `UpgradeDef` cards. Their normal RuleSet
  effects apply; stackable cards may repeat in a loaded config. Archetype cards
  are only listed once the live runtime installs that archetype.

Descriptions and effective caps (damage/fire-rate/width multipliers, missile
count, options, fusion slots/essences/potency/recursion, weave caps, Fusion
recipe and resulting Weave stack) are shown in the right-hand detail panel.
The editor draft is pending until **APPLY**; switching between the A/B drafts
keeps both pending drafts.

**APPLY** validates the draft, replaces only the selected rack slot's config,
loads its Fusion/Weave banks, clears transient shots and resumes play. Applying
to the parked slot prepares it without touching the active gun; Tab then swaps
it in. Shared WeaponDef/UpgradeDef/LayerDef resources and the other slot are
never mutated.

### Randomize and component locks

**RANDOMIZE UNLOCKED COMPONENTS** rolls a new combination for the build being
edited. Use **LOCK** beside Primary, Archetype, Evolution, Missile, Fused Guns,
Essences, Weave Layers or Upgrade Cards to keep that component exactly as it is.
Locked rows say **LOCKED** in gold; click again to unlock. Locks belong to A or B
independently and survive reopening the editor during the same lab session.
They constrain randomization, so you can still edit a locked row manually.

The roll uses the live catalogs and normal build validation, including evolution
requirements, compatible transformations and Fusion/Weave caps. Locked
evolutions constrain the remaining choices to compatible builds. If the locks
leave no different valid combination, the editor reports that nothing changed.
The result remains a pending edit until **APPLY**; the other build stays intact.

## Controls in the editor

- Keyboard: **1/2** edit A/B, **arrow keys / W S A D** move focus,
  **Enter / Space** activates the focused field/button, **Esc** closes a
  dropdown first, then closes the editor back to play.
- Gamepad: **d-pad** moves focus, **A** activates, **B** closes a dropdown or
  the editor, **Y** switches the edited build. D-pad and A are handled directly
  because the project's `ui_accept`/`ui_down` actions are keyboard-only.
- Mouse: click any field/button; option list rows are clickable; clicking the
  dropdown backdrop closes the dropdown.

Opening the editor pauses the world, removes the live loop from physics,
cancels charge/beams, blocks the controller's intent source, and consumes
key/joy events so gameplay actions cannot leak. On close, held-key state is
re-synchronised with the inner intent source and a per-action release gate keeps
any still-held gameplay action suppressed until it is released, so a held
Tab/F/Space cannot become a fresh press; close never leaves the lab. **EXIT
LAB** is the explicit separate action that asks the parent controller to return
to the title.

## Range scenarios

The scenario button cycles four bounded scenarios:

1. **Durable target** — one real enemy with high HP at a fixed station.
2. **Respawn group** — three real enemies that respawn on separate bounded
   timers (never more than three live).
3. **Reflect shots** — a durable target plus periodic real
   `ProjectileClass.REFLECTABLE` enemy rounds spawned into `BulletField`.
4. **Empty range** — no automatic targets, for manually spawned enemies.

### Choose enemies to spawn

The **RANGE / SPAWN ENEMIES** controls sit at the top right of the editor:

- Choose a production enemy in the enemy dropdown.
- **COUNT** cycles 1, 3 or 5.
- **MODE** selects **Stationary** or **Normal** movement.
- **SPAWN** adds the requested enemies to an empty range, retaining earlier
  manual spawns up to the displayed limit. Enemies use their real HP and weapons.
- **CLEAR ENEMIES** clears the range and shots. Choose a scenario to return to
  the automatic durable/group/reflection targets.

Spawning leaves the editor open so you can finish preparing the range. **CLOSE**
or **APPLY** resumes play. **RESET ARENA** clears manually spawned enemies and
keeps your equipped builds. Safe mode also applies to manually spawned enemies.

### Damage numbers

Floating numbers above enemies show accepted damage by default in the lab.
Rapid hits may combine briefly to keep beams and layered attacks readable;
fractional damage is retained. Rejected or invulnerable hits do not create
numbers. **DAMAGE: ON/OFF** in the range controls toggles the display. Numbers
pause with the editor, clear with the range, and respect reduced-motion settings.

Normal fire, F charge, Q parry, E lock-on and Tab work through production
input. **Safe mode is on by default**: the ship stays invulnerable to ordinary
contact so the range is safe, but when a real parry is armed and a cancellable
shot is in reach, the filter opens the production vulnerable contact path for
that tick. `GameWorld` calls the real `CombatKit.resolve_parry`, so parry /
reflect / perfect facts and return shots are genuine; a temporary one-point
shield guard absorbs a stray hit on that tick so a mistimed parry cannot end the
run. Turning safe mode off restores ordinary vulnerability.

**RESET ARENA** is repeatable: it clears player/enemy bullets, missiles,
ripples, beams, Fusion payload rings, woven shots, charge state and targets,
returns the ship to the spawn point, respawns the selected scenario, and keeps
both selected builds, their Fusion/Weave configuration and the active rack
slot. Range ticks are bounded by shared pools (`BulletField`, `LayerSim`) and
the scenario caps (3 automatic targets, 3 scripted incoming shots) and the
manual-spawn limit displayed in the range controls.

## Isolation and parent integration

The lab is designed to run in the isolated training lifecycle with a fresh
temporary `RunState` (`meta = null`, `arcade = null`, no track, no typing, no
campaign schedule) on production fixed 60 Hz ticks. `WeaponLabSession` itself
never writes profiles, snapshots, history, leaderboards, unlocks, discovery
records or replay data. The parent controller must also guard its own
persistence paths (notably `RunController._on_fusion_ignited`, score/history
recording, and Continue snapshot saving) with the lab/training flag.

The parent attaches it as follows (also published in
`docs/progress/WI-FREEPLAY.md`):

```gdscript
# Fresh isolated RunState/GameWorld as in training/practice, practice = true.
world.setup_run(layout, run.rules(), 3, HumanIntent.new(), false, true)
world.weapon_rack = run.rack
world.controller.weapons.bind_rack(run.rack, run.run_seed)
world.begin_sector(stage, run.rules(), run.sector_rng(), 0, null, 0)
var lab := WeaponLabSession.new()
ui_host.add_child(lab)
if not lab.attach(world, run, ui_host):
    # handle failure
lab.open_editor()          # or start directly in play with editor closed
```

While attached the session owns `world.step_hook` (bounded target/tick
updates), `world.controller.intent_source` (input block + safe parry guard),
`EventBus.weapon_swap_requested` (unless `session.handle_swap_requests = false`)
and `EventBus.weave_changed` summary. `session.detach()` restores all hooks,
intent, world runtime flags, rack binding and `WeaveMods.mirror`, clears range
shots/targets, and frees the panel. `session.exit_requested` is the panel's
EXIT LAB intent for the parent to return to title (and then `detach`).

Every active or parked Apply replaces that rack slot with a fresh
`WeaponBuild` (without changing `identity_revision`) and invokes the optional
typed `session.build_replaced_handler(slot, previous, next)` after the rack slot
points at the new build. RunController wires this to
`WeaponSystem.replace_build(slot, previous, next)` ->
`ArchetypeExecutor.replace_build`. Replacement retires that slot's causes and
pending state without transferring them to the new build or resetting the
other slot's clock. Active Apply clears transient shots and charge; parked
Apply keeps the active gun/bullets and drops live charge before resuming.

## Available mechanic identities

All 28 production `WeaponDef`s and twelve mechanic identities are available.
The lab and campaign share the same admission gate: a live definition, executable
routes, and supported side/rail operations are required. The lab exposes:

```gdscript
WeaponLabConfig.set_archetype_provider(func() -> Array[Dictionary]:
    # rows: {id, display_name, description, evolutions:[{id, display_name, description}]}
)
```

RunController supplies `WeaponSystem.supported_archetypes` as this provider.
The admitted identities are **Mirror Engine, Solar Lance, Graviton Well,
Chrono Fracture, Thunder Cathedral, Blood Bloom, Orbital Foundry, Phase Guillotine,
Singularity Driver, Storm Harvester, Prismatic Choir, and Void Anchors**.
Unknown or unrouted identities are rejected by validation.

Each identity has two authored evolutions. Evolution selections install real
registry cards and require the matching equipped identity plus the families
actually selected in its resolved build. Having a family somewhere in raw
inventory is insufficient if composition caps excluded it. The same policy
checks campaign offers, lab selections and restored saves; an unearned saved
evolution id cannot activate its mechanic.

### Contextual charge controls

- Hold **F / left trigger** and release for Solar, Graviton and Singularity
  charge actions. Short taps and cancelled holds do not create a charged attack.
- **Prismatic Choir:** hold through stage 1 and release to place a prism, then
  back up and fire energy shots through it. Split children cannot split again.
- **Void Anchors:** hold through stage 1 and release to place an anchor. With
  **Implosion** installed, stage-2-or-higher release collapses the anchors.
- Choir, Anchors and Driver keep their ordinary primary firing while their
  dedicated charge action is held. Identity charge consumption is independent
  of whether an identity replaces ordinary primary fire.

Swap, pause, edit, typing, tunnel transitions and death cancel live charge
without releasing an attack. Parked behavior clocks stay frozen until that
build is active again.
