# WI-ACCESS-UI contract

## Verified bounded handoff

Final UI/core/run wrapper: **579 tests / 24,665 assertions passed**, including
14 lab-menu tests, 11 acquisition-policy tests and 10 offer-panel tests. Log:
`/tmp/opencode/wi-acquire-menu-verified.log`. No script/parse/load/ignored-suite
errors. Known resource-shutdown diagnostics remain.

Rendered Compatibility main-scene check at 1280x720: actual Enter and gamepad A
each emit exactly one lab intent and zero campaign starts; title/pause controls
fit their menu layouts. `/tmp/opencode/wi-menu-capture.log` and
`wi-{title,pause}-lab.png` contain evidence. Runtime consumers remain WI-ACCESS.

### Parent fixture correction after real dispatch

The combined UI/core/run wrapper collected 579 tests; 577 passed. The two new
focus-domain fixtures incorrectly required focus to stay put, although returning
input to Godot correctly permits native GUI navigation. GPT-6 Astra takes the
narrow named-test amendment: compare actual dispatch with the title-local input
handler disabled, then enabled, from the same external control. This verifies
preserved native ownership instead of forbidding normal GUI movement. Production
source stays Kimi-authored; Kimi independently reviews this parent test amendment.

### Kimi independent review of the parent fixture amendment

**Approved; no findings.** Reviewed the GPT-6 Astra amendment in
`tests/ui/test_weapon_lab_menu.gd` against
`/tmp/opencode/wi-acquire-menu-affected.log`. `_native_pad_focus` disables only
`TitleScreen._input`, leaving native Godot GUI dispatch intact, then measures
the native focus target from the same origin and d-pad direction using a full
real press/release. It restores the title handler before the test refocuses the
origin and repeats identical dispatch, so the enabled-vs-native comparison
isolates the local handler's effect. The remaining text and lab/campaign-intent
assertions stay meaningful. This correctly checks preserved native ownership
instead of forbidding legitimate GUI movement, and directly addresses the two
fixtures behind the 577/579 result. No production behavior, global binding,
warning suppression or scope changed. Kimi did not edit the amendment or run
the engine; parent retains the rerun and rendered verification.

## Parent verification and escalation

The corrected UI/core suites pass: **425 tests, 13,551 assertions**, log
`/tmp/opencode/wi-lab-menu-affected-tests.log`; no script/parse/load errors or
ignored suites. Rendered Compatibility checks at 1280x720 show the title and
pause controls fit without overlap. Enter on the focused Weapon Lab button
emits exactly one lab intent and zero campaign starts.

Actual `InputEventJoypadButton` A activation failed: zero lab intents. In the
running Godot 4.8 project, `ui_accept` contains only keyboard events; setting
FOCUS_ALL is insufficient. The two handoff attempts have exposed a fixture
failure and a real input gap. This ticket now routes to **Kimi 3.1 Pro** for the
bounded controller fix under the same title/pause/menu-test lease. No other
worker owns these files now. Parent independently reviews and repeats actual
event/render checks. The runtime/lab configuration owners remain separate.

Required additional checks: actual gamepad direction/accept events reach and
activate WEAPON LAB and EDIT BUILD exactly once; hidden controls remain excluded;
keyboard Enter still works once; title options and open modals retain their
input ownership. Prefer local menu handling over changing global user bindings.
If another source file is essential, request an exact lease first.

Route: DeepSeek Flash. Parent independently reviews.

Own `src/ui/title_screen.gd`, `src/ui/pause_menu.gd`,
`src/core/event_bus.gd` (only the three lab signals), new
`tests/ui/test_weapon_lab_menu.gd` and UID, and this progress file.

Implement title WEAPON LAB button and pause EDIT BUILD button using the three
signals specified in `docs/integration/weapon_identity/access_integration_notes.md`.
The title button emits weapon_lab_requested; pause EDIT BUILD emits
weapon_lab_edit_requested after closing the pause overlay. Only show/focus it
when weapon_lab_active_changed(true) has been received. False/title clears it.
Preserve training, How to Play, stage select, normal start and all existing
menu focus. Do not reach into core or edit any other file. Parent owns runtime
signal consumers and ARCHITECTURE update. No new key binding is required.

Named new checks: title button emits exactly one intent and no campaign start;
button is keyboard/pad focusable; lab edit is hidden/unfocusable in ordinary
play; lab activation exposes it; edit closes pause and emits exactly one edit
intent; lab exit clears the affordance. Existing tests stay read-only.
Run UI suite through tools/run_tests.sh after parent import. No imports or
engine work in the shared worktree. Document code/tests separately from runtime
and rendered verification; entry is not complete until core wiring lands.

## Gamepad activation escalation handoff — Kimi 3.1 Pro

Status: **source and regression tests complete; engine verification pending
parent**. The earlier 425-test / 13,551-assertion green run predates this
escalation. The first escalated parent wrapper ran the new menu suite at 9/12;
all three failures were only missing standalone-fixture `confirm` actions
(`/tmp/opencode/wi-acquire-menu-targeted.log`, lines 84-143), while the nine
behavioral tests passed. The fixture now calls production
`InputSetup.ensure_actions()` before real event dispatch, with no error
suppression or blanket ignore. Per the lease this worker did not run Godot,
imports, tests or captures, and did not edit the parent's source cache or
external repro.

Root cause: the running project's `ui_accept` contains only Enter, Kp Enter and
Space. `FOCUS_ALL` makes the lab buttons focusable but does not make a real
`InputEventJoypadButton` A press activate them.

Bounded local fix:

- `src/ui/title_screen.gd`: real d-pad Up/Down presses move through the visible,
  enabled, focusable title buttons, so WEAPON LAB is reachable from START RUN.
  Parent review caught the first version trapping foreign focus in that list;
  movement now declines and leaves the event unhandled for the seed field,
  MetaShell buttons/name editing, or any other non-title focus owner. A emits
  the existing button's `pressed` signal only when WEAPON LAB is the
  visible, enabled focus owner. Left/Right are deliberately untouched and stay
  with `RunOptionsPanel`'s Pew Pressure ownership; normal Start/confirm is
  unchanged. Intro, How to Play, stage select, Codex and MetaShell overlays
  block the local handler. Keyboard activation remains Godot's existing
  `ui_accept`/Button path.
- `src/ui/pause_menu.gd`: real d-pad Up/Down uses the existing pause focus list,
  now filtered with `is_visible_in_tree()` as well as disabled/focus checks.
  A activates only the focused, visible, enabled EDIT BUILD button while the
  lab is active. Settings, help, Codex and MetaShell retain their guards.
  EDIT BUILD still closes/unpauses before its single edit intent. Other pause
  buttons and keyboard activation are unchanged.
- No `InputMap`, `InputSetup`, EventBus, runtime, freeplay, scene or global
  binding edits were made. The three existing lab signals remain sufficient.

`tests/ui/test_weapon_lab_menu.gd` now drives real press/release events through
`Input.parse_input_event`, rather than relying on `focus_mode` or manually
emitting `pressed` for the activation proofs:

- title Enter activates WEAPON LAB exactly once with zero campaign starts;
- title d-pad navigation reaches WEAPON LAB and A activates it exactly once;
- hidden title controls are skipped;
- real d-pad events preserve seed editing text/focus and never start a run;
- real d-pad events preserve MetaShell button and pilot-name editing focus;
- How to Play, Codex and MetaShell reject background lab A activation;
- ordinary pause d-pad navigation skips hidden EDIT BUILD;
- active pause d-pad navigation reaches EDIT BUILD;
- pause A closes/unpauses and emits exactly one edit intent, with the existing
  ordering assertion intact;
- pause Enter retains exactly-once activation;
- pause settings/help/Codex/shell guards reject stale background A activation.

The existing lifecycle checks for hidden/unfocusable ordinary play, lab exit and
title-state clearing remain. New named tests are
`test_title_dpad_reaches_weapon_lab_and_a_emits_once_without_campaign_start`,
`test_title_gamepad_focus_skips_hidden_controls`,
`test_title_dpad_preserves_seed_editing_focus`,
`test_title_dpad_preserves_metashell_button_and_name_focus`,
`test_title_gamepad_lab_activation_respects_open_modals`,
`test_pause_edit_build_keyboard_enter_activates_exactly_once` and
`test_pause_gamepad_edit_activation_respects_settings_and_open_modals`.
`tests/ui/test_weapon_lab_menu.gd.uid` is unchanged.

Parent verification requested: rerun `test_weapon_lab_menu.gd`, the UI/core
suites, and `/tmp/opencode/wi-menu-capture.gd` (extended as needed to send real
d-pad plus A to both title WEAPON LAB and pause EDIT BUILD). Confirm one lab
intent and zero campaign starts per activation, one edit intent per pause
activation, unchanged Pew Pressure Left/Right behavior, and no activation from
an open modal. Rendered layout was already accepted at 1280x720 and this change
does not alter control geometry.

## Implementation handoff — UI source and tests only

Status: UI code complete and handed off; **not yet fully engine-verified**.
Per the contract this worker did not run Godot, import, cache or tests. Parent
must rerun the UI suite after import. Runtime entry and rendered-menu
acceptance remain pending core wiring.

First parent review run (wrapper in `/home/mojo/.cache/ballet-check`, log
`/tmp/opencode/wi-lab-menu-tests.log`): **6/7 passed**. The sole failure was the
new test's ordinary-play check calling `grab_focus()` on the intentionally
hidden `FOCUS_NONE` edit button, which makes the engine emit a warning that GUT
correctly treats as a failure. Correction: removed that deliberately invalid
`grab_focus()` call; the test now verifies hidden/disabled/`FOCUS_NONE` plus
the real keyboard/pad navigation assertion that Resume moves straight to
Restart. The positive lab-active focus assertions are unchanged, and no
production code, warning suppression or unrelated files were changed. Parent
rerun pending.

Source changes (exclusive lease respected):

- `src/core/event_bus.gd`: declared only the three lab boundary signals:
  `weapon_lab_requested()`, `weapon_lab_edit_requested()` and
  `weapon_lab_active_changed(active: bool)`.
- `src/ui/title_screen.gd`: added the real `WeaponLabButton` (`weapon_lab_button`,
  text `WEAPON LAB`) to the existing title help row, focusable with
  `Control.FOCUS_ALL`. `open_weapon_lab()` closes title modals, clears a stale
  training intent, emits only `weapon_lab_requested` and never touches seed,
  StageCampaign or `start_requested`. Existing start/training/stage/help/credits
  paths are unchanged.
- `src/ui/pause_menu.gd`: added `EditBuildButton` (`edit_build_button`, text
  `EDIT BUILD`) after Resume. It starts hidden, disabled and `FOCUS_NONE`.
  `weapon_lab_active_changed(true)` exposes it as an enabled `FOCUS_ALL`
  control; `weapon_lab_active_changed(false)` and `state_changed("title")` hide
  and unfocus it. `edit_weapon_lab_build()` is a no-op unless active, clears
  `get_tree().paused`, emits `pause_toggled(false)` so the overlay closes, then
  emits exactly one `weapon_lab_edit_requested`. `_move_focus()` now ignores
  hidden, disabled and non-focusable buttons so existing pause navigation (and
  MetaShell's rebuilt `_buttons` list) stays correct while the conditional
  button is absent.

New tests (not yet executed):

- `tests/ui/test_weapon_lab_menu.gd` (+ `tests/ui/test_weapon_lab_menu.gd.uid`)
  names the six contract checks plus title-state clearing:
  - `test_title_weapon_lab_button_emits_exactly_one_intent_and_no_campaign_start`
  - `test_title_weapon_lab_button_is_keyboard_and_pad_focusable`
  - `test_pause_edit_build_hidden_and_unfocusable_in_ordinary_play`
  - `test_weapon_lab_activation_exposes_pause_edit_build`
  - `test_pause_edit_build_closes_pause_and_emits_exactly_one_edit_intent`
  - `test_weapon_lab_exit_clears_pause_edit_build_affordance`
  - `test_title_state_clears_pause_edit_build_affordance`

Ownership notes / remaining integration for parent:

- No existing tests, scenes, core controller files, freeplay files, ARCHITECTURE
  or BACKLOG were edited. No commits or pushes were made.
- Parent still owns the `RunController` consumers for the three signals, the real
  isolated lab lifecycle/persistence guards, ARCHITECTURE updates, real-main
  entry checks, and rendered/human menu verification.
- Suggested parent checks: `tools/run_tests.sh -gselect=test_weapon_lab_menu.gd`,
  the full `tests/ui/` suite, `test_event_bus.gd` and `test_no_static_node_refs.gd`
  (new pause listeners must disconnect on free), then the integration save /
  transition proofs after core wiring.
