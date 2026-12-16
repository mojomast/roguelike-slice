# WI-RAIL independent review

Author Kimi; reviewer GPT-6 Astra. Combined import is now clean after the
runtime signature correction, and the affected suites are running. Source
review found a coordinate-frame blocker before rendered acceptance:

`RailArchetypeSpace._refresh_basis` continually points `_forward` at the current
reticle. `aim()` projects that same direction, so the behaviour effectively sees
constant Vector2.RIGHT even as the player changes aim. Meanwhile beam primitives
retain their launch forward/lateral vectors. Thus accepted damage can track a
new reticle immediately while the visible beam remains on its old direction,
bypassing Solar's steering limit. Overload lock has the same mismatch.

`targets()` also drops the entire up-axis without a physical intersection veto:
targets well above/below the ray can flatten onto its centreline and take damage.
World-fixed sunlines inherit the current moving origin rather than their launch
location. These are live geometry/ownership errors, not a visual tuning request.

Keep the same behaviour/cooldown/damage implementation. Define a consistent
perspective coordinate contract and validate accepted contacts against the
actual native geometry represented by the effect. Preserve Solar's turn-rate,
locked overload and stationary sunline intent through reticle/player motion.
Add regressions with vertical/off-ray targets and a moved reticle/player, showing
rendered primitives and effective damage agree. No new parallel mechanic model.

The parent also requires a true main CampaignTunnel enter/step/return proof:
current swap-return test manually binds/closes an adapter and manually calls
WeavePresenter.note_shot; it cannot alone establish actual tunnel return. Extend
the owned test file to exercise production tunnel lifecycle and shot ownership.

Original rail lease applies. Propose any necessary shared executor API through
runtime_contract.md/progress, rather than editing core or behaviour files.
