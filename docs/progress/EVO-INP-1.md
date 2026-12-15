# EVO-INP-1: Input profiles and rebinding

## Done

- Added `src/core/input_profiles.gd` (`InputProfiles`):
  - `profiles()` builds fresh deep copies from `InputSetup.KEY_BINDINGS`,
    `PAD_BUTTONS` and `PAD_AXES`. `classic` is identical to today's bindings.
  - `reflect` moves gamepad parry to `JOY_BUTTON_RIGHT_SHOULDER`, keeps R3 as
    a secondary, removes the shoulder from power (power keeps B), and adds
    `KEY_G` as a second keyboard parry key (unbound in classic).
  - `apply(profile_id)` rebuilds InputMap events only for actions whose desired
    events differ from the current map.
- Added `src/core/input_rebind.gd` (`InputRebind`):
  - `rebind(overrides, action, event) -> {ok, conflicts, overrides}` detects
    keyboard, pad button and pad axis conflicts against every other action and
    rejects the change when conflicts exist.
  - `to_save()` / `from_save()` round-trip overrides as plain dictionaries and
    ignore unknown actions.
  - `PROTECTED` actions (`pause`, `confirm`, `restart`, `pick_1`, `pick_2`,
    `pick_3`, `weapon_swap`) cannot be unbound.
- Added `tests/core/test_input_profiles.gd` with the two named profile tests.
- Added `tests/core/test_input_rebind.gd` with the two named rebind tests.
- Nothing calls `InputProfiles.apply()` at startup; default remains classic.

## Tests seen

- `timeout 600 tools/run_tests.sh -gselect=test_input_profiles.gd`: 2/2 passed.
- `timeout 600 tools/run_tests.sh -gselect=test_input_rebind.gd`: 2/2 passed.
- `timeout 2400 tools/run_tests.sh`: 535 scripts, 2267 tests, 2263 passing,
  4 pending/risky (pre-existing RenderingDevice and stage-wave skips), no new
  failures.

## Left for later tickets

- WIRE ticket: options UI and loading/saving profiles/overrides through
  `Settings` or a dedicated options store; `InputGlyphs` currently still reads
  only the classic tables.

## Assumptions

- `overrides` maps action name -> Array of `InputEvent`; `rebind` replaces the
  action's effective bindings with the single new event.
- `event == null` (or an empty key) is the unbind request.
- Typing-mode reads raw text keys, so protected actions are the modal controls
  typing segments rely on: pause, confirm, restart, pick 1-3 and weapon swap
  (draft picker swap echo).
