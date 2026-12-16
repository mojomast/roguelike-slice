# WI-ACQUIRE independent review

Author DeepSeek Flash; reviewer GPT-6 Astra. Stable sorted live catalog,
primary/secondary distinction, private-seed draws, eligibility and panel intent
ownership reviewed. The first policy fixture used an unsupported GUT argument;
the author corrected that without weakening deep equality.

Parent wrapper collected and passed all **11 policy and 10 panel tests** within
the 579-test / 24,665-assertion UI/core/run pass. No ignored scripts or parse
errors. Generated all five missing UID sidecars with Godot in the parent cache
and carried them back with their source files.

Catalog/policy accepted for integration. Standalone panel rendering found a
zero-size root and top-left anchored popup: `set_anchors_preset` retained the
zero offsets/size rather than filling the viewport. Parent takes the narrow
panel-root correction (`set_anchors_and_offsets_preset`), independently reviewed
by Kimi. Actual offer/equip/save/tunnel and opening-minute acceptance remain
pending WI-ACCESS. No claim of live acquisition from pure policy tests.

## Kimi review of the parent panel-root correction

**Approved; no findings.** In `WeaponOfferPanel._ready`, the parent-authored
`set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)` is the correct
counterpart to the existing Dim and Center setup. The panel is already parented
when `_ready` runs, so the call resolves both anchors and offsets against its
Control parent or the viewport beneath a CanvasLayer. This gives the root a real
full-view rectangle; the existing full-rect Dim then covers that same area and
CenterContainer can center the PanelContainer instead of laying it out at the
zero-size origin.

The correction does not add a focus stop, callback or activation path: root
focus remains `FOCUS_NONE`, keyboard/pad ownership remains the existing visible
panel `_input` guard, and root/Dim `MOUSE_FILTER_STOP` now blocks pointer input
across the intended modal area. Hidden and `_finish()`ed panels no longer
participate in GUI hit testing. Thus the larger root rect is consistent with
modal input ownership rather than an unrelated input behavior change. Kimi made
no source/test edits and did not run the engine; parent retains tests and the
rendered capture check.
