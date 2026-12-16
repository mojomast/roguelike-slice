# WI-RUNTIME independent review

Author Kimi; reviewer GPT-6 Astra. First combined engine check is running in
the parent cache, with active rail/audio/freeplay leases excluded. No integration
completion is claimed until actual runtime tests collect and pass.

Source findings requiring correction within the original runtime lease:

1. **Successive snapshot freshness.** RunSnapshot.capture serializes
   weapon_slots before capture_executor updates each build.mechanic_state.
   restore_executor copies executor states only into empty build state. A second
   save with previously populated state can therefore restore the first save's
   Mirror store rather than the newest one. Capture once before serializing
   slots, or define one authoritative restore state. Add a two-successive-save
   regression where captures/fire change the store between saves.
2. **RNG state through JSON.** Executor stores 64-bit RNG states as JSON numbers
   and converts them back to int. Godot JSON numbers use double precision; test
   an exact large state and subsequent random sequence across the actual JSON
   round trip. Use a lossless representation with legacy defaults preserved.
3. **Classic modifier selections.** WeaponBuild.from_dict restores modifier_picks
   only inside nonempty valid archetype_id. Explicit family choices on ordinary
   guns are equally per-build data and must round-trip without an archetype.
4. **Binding a different rack.** bind_rack resets seeds but retains configured
   IDs/revisions/behaviours/contexts. A different rack with equal revisions can
   reuse the previous build's mechanic state. Add a real different-rack test
   and reset/reconcile transient ownership on that boundary; same-rack swaps
   must continue preserving state and clock.

Also check new empty-cause duplication in every ordinary bullet add/remove:
the no-archetype hot path should not allocate cloned dictionaries solely for
optional metadata. This is a targeted runtime concern, not a pool rewrite.

WI-ACCESS core/equipment mutation remains gated on this review correction.
WI-RAIL and WI-AUDIO use the pinned adapter/semantic contract independently.

Freeplay consumer requirement: applying a configuration replaces a slot with a
new WeaponBuild object. Its archetype/revision may equal the prior object.
The per-slot `_configure` cache must recognize object identity replacement and
retire/rebind that owner's old outputs without losing another slot's effects.
Provide an explicit replacement API if automatic object tracking cannot do so;
publish it in runtime_contract.md. See WI-FREEPLAY-REVIEW.md findings 3–4.

The freeplay handoff now supplies `build_replaced_handler(slot, previous, next)`
after slot assignment. Required published API: `ArchetypeExecutor.replace_build`
and `WeaponSystem.replace_build` proxy, preserving other-slot state and clock.
The earlier fixes did not include this boundary; it is still a blocker before
WI-ACCESS takes core. Add active/parked same-id/equal-revision replacement tests,
including deferred work and owner-specific retirement. Also expose a typed
public accepted-contact entry for the rail adapter instead of its direct call
to `_note_contact`. Parent combined import currently has zero parse diagnostics.
