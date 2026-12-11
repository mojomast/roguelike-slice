# UPG-2 progress: draft reroll, skip and banish

## Done
- `UpgradeRegistry`: banish set (`banish`, `is_banished`, `clear_banished`); `roll_offer`
  skips banished cards; `reroll_offer(rng, owned, count, require_tag, exclude)` draws a
  fresh seeded offer and prefers cards outside the current offer.
- `DraftPicker`: Reroll/Skip/Banish buttons (`%RerollButton`, `%SkipButton`,
  `%BanishButton`), R/S/B keyboard, B-then-1/2/3 banish, one reroll per draft, `shards`
  plus `shards_to_lives()` (3 shards per ship), and local `setup(registry, rng, owned)`.
- Local intents declared on `DraftPicker`: `reroll_requested`, `skip_requested`,
  `banish_requested(index)`. No changes to `EventBus`, `RunState`, `RunController` or the
  autopilot pick logic.
- Tests: `tests/ui/test_draft_reroll.gd` (all five named cases).

## Left
- RunController wiring (below). The picker is not connected to it yet because this ticket
  may not edit `src/core/run_controller.gd`.
- Godot is not available in this sandbox, so GUT was not run here.

## RunController wiring (3-6 lines)
1. Keep the `DraftPicker` node; before emitting `upgrades_offered`, call
   `picker.setup(registry, <seeded draft rng>, run.upgrade_ids)`.
2. Connect `skip_requested`: apply `picker.shards_to_lives()` as extra lives (then reset
   the consumed shards), hide the picker and `_next_sector()`.
3. Connect `reroll_requested` and `banish_requested`: mirror `picker.current_offer()` into
   the controller's `_offer` so later `upgrade_chosen` ids resolve.
4. Keep `autoplay_pick` and `choose()` untouched; the bot never rerolls, skips or banishes.
5. Reset shards when starting a new run.

## Assumptions
- Three shards convert to one ship via integer floor; shards persist across drafts in a run.
- Skip may be used once per draft; reroll once per draft.
- Banish removes the card from the current offer and draws a replacement when possible.
