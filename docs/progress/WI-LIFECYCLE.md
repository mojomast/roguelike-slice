# WI-LIFECYCLE — shared executor (Astra author; review pending)

Lease: `docs/integration/weapon_identity/finish_contract.md` WI-LIFECYCLE.
Admission remains owned by parent after P2.

## Side/rail API handoff (published before implementation)

- No new ArchetypeSpace methods. In `WeaponSystem` and `RailWeapons`, **decouple
  `executor.consumes_charge()` from `has_archetype_main()`**. Use the former for
  default-stage enabling, disabling legacy auto-completion and taking the
  heat-gated `release_charge(payload, allowed)` branch (return before stock).
  Keep the latter for replacing ordinary main fire. Choir, Anchors and Driver
  are augments with dedicated charge actions. Pass `ChargeWiring.DEFAULT_STAGES`
  with `Mode.AUTO_FIRE` (dedicated charge key even when autofire is disabled)
  for transforming identities without weapon stages. Keep normal firing enabled.
- Call `executor.note_charge_started()` when a hold is actually accepted
  (`charge_wiring.model.is_charging()` after tick; idempotent). Keep forwarding
  `note_charge_stage(stage)` edges. Forward every released payload including
  `released=true, fire=false` (cancels, never a shot); for non-consuming
  identities `release_charge` returns false, preserving stock. Forward wiring
  cancellations, including internal weapon changes, via `cancel_charge(reason)`.
- Once per **accepted ordinary primary** volley / beam damage pulse, not options,
  missiles, attempts or children: `executor.note_primary_fire(damage, energy)`.
  Pass actual primary damage and whether it is a splittable energy shot (beam,
  rail, bolt etc.). This hook drives prism splits and passive attack audio.
  Retain `set_fire_damage(base_damage)` before main/release for Chrono.
- `executor.set_audio_metadata(slot, metadata)` accepts `signature`, `element_ids`,
  `modifier_ids` from the resolved plan; `executor.note_audio_phase(phase)` for
  accepted `synergy`/`overdrive` gameplay facts the executor cannot observe.
  Runtime owns build, evolution, charge, attack, impact, reflect and cancel cues.
- Control: hold F/LT through stage 1 then release to place a prism or anchor
  at the hull. Back up and fire through prisms. With Implosion equipped,
  release at stage 2+ to collapse deployed anchors. No auto-placement from
  normal fire. Driver releases compression on charged release only.

## Implemented

- Active-slot elapsed ticks/seconds are captured in the existing v1 executor
  payload. Old saves fall back to the rack time. Slot record ages, cooldowns,
  delays, orbit phase and hit callbacks use active elapsed time; effect order,
  budget and launch identities use the monotonic rack tick. A parked contact can
  still credit its owner. Construct output drains only from the active slot.
- Swaps preserve Mirror storage, Chrono history and stamps, conductor/mark
  records, orbit slots, graze meter, earned Remnant and timed local geometry.
  Continuous Solar output and Graviton wells/held shots retire on park. A
  perspective switch clears coordinate/target/projectile-specific state in
  **both** slots, resets the movement sample and fact queues, and keeps
  player-local inventory such as Mirror energy and Foundry slots. Side shots
  already launched keep their owning adapter and reservation across a tunnel.
  Death hard-resets both behaviours and retires causes; close retires all.
- Executor saves omit transient outputs and ready/deferred world operations.
  Restore clears old causes and ignores even legacy undrained output, without
  releasing the trigger. Active Solar lines and Graviton fields reconstruct
  their views on drain, not damage or sound. Real saved deadlines govern future
  hits. Pool-backed orbit handles cannot cross a load. Live secondary counts
  come from surviving behaviour work and launch causes, including other-slot
  ownership on replacement, never stale saved counters. Standalone behaviour and
  EffectBudget debug round trips retain their own richer snapshot contracts.
- Choir and Anchors use contextual release at the normal firing origin. The
  split route reuses the ordinary damage sample, sets `split=true` on each
  child and uses bounded ray regions. Only Implosion supplies collapse radius;
  without it a higher-stage release still places an anchor. Singularity keeps
  earned Remnant separately from unspent hold energy. Rejected, short or stale
  wiring payloads cannot release it. Pass the real `released` and `fire` fields;
  legacy executor stage-only calls remain supported.
- `ArchetypeAudioFacts` publishes through `weapon_audio_requested`, coalescing
  attack, impact and reflect per slot/tick. Existing first-proof semantic hooks
  are retained; audio owner should avoid layering them twice. Charge-start and
  sustain are edge-triggered; explicit cancel or accepted release ends the hold.
  Build metadata is copied, never used to run gameplay. No catalog flags changed.

## Verification and failures

Godot `/tmp/opencode/g48/Godot_v4.8-stable_linux.x86_64`, XDG data home
`/tmp/opencode/wi-lifecycle-user`, isolated worktree `pew-wi-lifecycle`.

- `bash tools/run_tests.sh -gselect=test_identity_lifecycle.gd`: **6/6,
  147 assertions**. All twelve identities, 321 inactive ticks, JSON restore,
  real budget reservations, stale outboxes, Chrono timing, field TTL, audio.
- The first contextual script had a helper named `_input` colliding with
  `Node._input`. GUT exited 0 while skipping the script. Renamed to
  `_charge_tick` and inspected the actual runner logs. Targeted rerun
  `-gselect=test_identity_context_controls.gd`: **4/4, 50 assertions**.
  Includes two solar split contacts from one normal primary, missed center,
  one linked-field pulse and one collapse per anchor, heat denial, tap,
  typing cancellation and Remnant. Final combined run also covers an old
  ChargeWiring release payload resubmitted a tick after restore.
- `bash tools/run_tests.sh -gdir=res://tests/weapons/archetypes,res://tests/integration`:
  **163/163, 7,778 assertions, 33 scripts, 22.48 s**. Final log
  `/tmp/opencode/wi-lifecycle-final.log` includes both named scripts, no GUT
  warnings/skips or script/parse/compile/load diagnostics. Existing shutdown
  report: two ObjectDB instances, one resource still in use. `git diff --check`
  passes. Import-generated art sidecars excluded from the commit.

## Remaining integration

Parent and rail owners must connect the above calls. P1 tests inject unadmitted
behaviour instances and drive production ChargeWiring and side damage authorities;
the primary sample is explicitly forwarded only while Choir is unadmitted. After
admission the same test requires the side WeaponSystem hook. Run the suite again
on the integrated branch. No campaign/lab acquisition, P2 rail parity, rendered
or human listening/play evidence, independent review or platform CI claimed.
