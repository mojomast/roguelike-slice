# WI-COMPOSE independent source review

Author Kimi; reviewer GPT-6 Astra. Engine checks remain pending the combined
runtime snapshot. The selected-family boundary and immutable contact metadata
are useful, but source review found two concrete gaps before acceptance.

1. **Legacy cache key mismatch.** Presenter keys empty explicit picks as an
   empty params signature; WeaveVolley.resolve instead substitutes bridge picks
   before calculating its resolution_key. Returning to an unchanged legacy
   build cannot reuse its cached plan. Use one canonical key policy and test
   object identity reuse after A/B/A; do not only compare equal dictionaries.
2. **Explicit selections and copy ownership.** Resolved stack_counts always
   copies the raw inventory, while composer returns bounded element_stacks and
   trigger_stacks for explicit selections. Side copy_scale and rail p.stack
   still use raw counts. Verify and define the intended live count source with
   a non-empty pick list that selects fewer copies than are owned. The selected
   accepted copies must drive gameplay in both spaces, with raw inventories
   preserved solely as inventory. Add a differential regression for this path.

Additional integration boundary: side note_kill still reads the latest plan,
and rail note_kill reads the current raw stack. Old-slot kill-trigger attribution
is not proven by the current nonlethal damage-capture tests. Coordinate with
WI-RUNTIME's accepted-cause facts; do not claim complete immutable kill ownership
until that path is exercised. This review does not authorize core file edits.

The compose lease is extended narrowly to `src/rearview/rail_weapon_layer_fx.gd`
for selected-plan element/trigger copy counts only. WI-RAIL owns separate
adapter/pool/motion/campaign files. Existing tests stay read-only.
