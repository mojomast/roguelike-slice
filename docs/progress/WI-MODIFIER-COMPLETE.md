# WI-MODIFIER-COMPLETE — author handoff

## Parent / rail owner integration API

* Woven contacts are self-contained. Remove the `layers.note_kill(self, at)`
  branch in `RailWeapons.hurt` (unattributed compatibility entry does nothing).
  Append `p.composition` after `p.look` to the mine-expiry `layers.explode`
  call in `rail_weapon_motion.gd` for lingering mine fields.
* Ordinary/executor roots: retain `side.weave_view.resolved_plan(side.weave)`
  at launch (use `r.weave` in rail). Keep the immutable dictionary reference,
  not a serialized event payload. After the authority accepts an actual lethal
  root only, call `side.weave_sim.note_accepted_kill(world, at, plan, overkill)`
  (`world` = WorldContext) or `r.layers.note_accepted_kill(r, at, plan, overkill, look)`
  (`at` native Vector3, `look` optional launch look). Call once at the HP edge;
  do not also forward woven/secondary, Fusion or global kills.
* `side.weave_sim.charge.reflect(plan, fact) -> bool` consumes an accepted
  perfect hostile reflection fact. When true, skip the reflected countershot
  for that fact. Use the same side object in rail. Keep base parry rewards.
* `side.weave_sim.charge.beam_dt(plan, dt) -> float` once per firing frame
  before the beam origin loop, in both WeaponSystemFire and RailWeaponFire.
  Zero means no beam this frame (retire side handles), positive replaces the
  damage integration dt only. Keep cooldowns and other clocks at fixed dt.

## Implementation

* `WeaveVolley` still resolves once. A frozen plan now includes the launch
  slot; a selected loadout also works with empty legacy inventory. All woven
  shots use the same arming operation, including ship-following orbiters and
  pulses (twice the interval, twice the woven impulse). No changes to the
  ordinary gun damage, Fusion or swap grant. The original data has summaries
  but no transformation tuning params; these timing/charge choices need
  campaign balance validation.
* `WeaveCharge` shares two live slot banks between views. Root distance / full
  volley range fills up to one extra volley-equivalent of energy. A perfect
  refund fills that bank once per projectile/tick. Only a successful spawn
  spends it. Equal-looking replacement plans cannot inherit charge. Banks
  and partial beam pulses are transient (cleared by sim reset, no new save
  schema). Beam integration accumulates 0.1 s of actual firing time per pulse.
* `WeaveFields` schedules up to 48 native-coordinate areas per space, using the
  existing per-tick damage limit. Fields divide the original blast over three
  pulses 0.1 s apart (including catalog on_hit with a field selection).
  A lethal root with excess instead banks exactly its overkill for one later
  blast. Both use native damage queries and do not themselves arm more areas.
* Woven root, direct elemental and DOT lethals use a before/after live HP edge
  on side, accepted damage and synchronous removal in rail. Their children
  retain the original plan and rail look, but cannot recursively rearm a kill.
  `on_destruction` uses the authored Nova ring; scale comes from selected copies.
  No global death subscription or kill-time budget refill. External callers
  own exactly-once delivery at their own accepted edge as described above.

## Verification

Godot 4.8 stable, `XDG_DATA_HOME=/tmp/opencode/wi-modifier-user`, headless
`tools/run_tests.sh`:

* `-gselect=test_family_composition.gd` 2/2, `-gselect=test_modifier_lethal_ownership.gd`
  2/2 initially, `-gselect=test_identity_transformations.gd` 6/6.
* Final `-gdir=res://tests/weapons,res://tests/rearview` **330/330** across
  71 scripts, 17,715 assertions, including the added third lethal DOT test,
  on_hit field test, all modifier, weave, Fusion, rack and rail regressions.
  `/tmp/opencode/wi-mod-folders-final.log`: no parse or script errors; Godot
  still reports ObjectDB/resource-in-use diagnostics on shutdown as with the
  existing composition fixture. No existing test edits or amendments needed.
* New tests use actual GameWorld and CampaignFlight kills after a real rack
  swap/replacement, negative guardian/invulnerability and generic death cases,
  child lethality without recursion, delayed HP deltas, moving origin geometry,
  volley cadence and energy across handoffs. The reflection fact and beam
  integration hook are exercised directly; live upstream calls, full combined
  suite/CI, campaign validation and independent review remain with the parent.
