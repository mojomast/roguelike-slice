# WI-ACCESS — live campaign and lab integration contract

Status: core lease transferred; owner Astra per the user's latest direction.
Further implementation and verification are handled directly by Astra. New
Astra-authored changes retain an explicit independent-review-pending status.
The acquisition/freeplay contracts and integration notes are
prerequisites; keep the verified Cel typing-modal correction.

## Exact file ownership after transfer

- `src/core/{run_controller,run_state,run_snapshot}.gd` (access/lab only).
- `src/weapons/{weapon_build,weapon_rack,weapon_system}.gd` (persisted equipment
  identity and its production resolver only; executor remains read-only).
- `src/ui/meta_shell.gd` (sandbox persistence guards only).
- New `src/run/weapon_access_flow.gd` and UID for bounded offer lifecycle.
- New `tests/integration/{test_live_weapon_acquisition,test_weapon_lab_entry}.gd`
  and UIDs, this note, `docs/integration/weapon_identity/access_contract.md`.

Parent retains architecture/backlog and menus. No EventBus edits needed: menu
intents already exist. No rail/typing/audio/art edits. Freeplay files stay with
their owner until separately transferred. Name any necessary additional file
before changing it. Existing tests remain read-only.

Existing worker handoffs are complete. Astra also owns bounded source/new-test
corrections recorded in WI-COMBINED-CHECK.md, WI-RAIL-REVIEW.md and
WI-FREEPLAY-REVIEW.md. No further model delegation is requested.

## Required behaviour

- Fresh normal human campaign gets three distinct opening choices and Keep
  before the first combat tick. Autoplay resolves deterministically without
  hanging; resumed/training/practice/Type Pew/daily/replay paths keep their
  contracts. Closing or selecting an offer must not leak held gameplay keys.
- Subsequent normal sector drafts retain real upgrade and Mirror/Solar choices,
  and include an eligible weapon opportunity. Explicit Equip immediately
  installs the displayed production id in the requested A/B slot; Skip resumes
  the original draft/route flow. Private offer RNG never changes existing RNG.
- Persist actual primary/secondary catalog ids on WeaponBuild. Ordinary guns
  and missiles have distinct fields and validation. Unknown optional ids safely
  fall back; no generated UpgradeDef is stored in upgrade_ids. Acquired guns
  survive swaps, sector restart, JSON Continue and tunnel return.
- Define the capsule/purchase interaction in access_contract.md before code:
  acquired primary has precedence over the old global active bar group until
  the player deliberately buys a replacement main slot; that clears only the
  active build's override. Missile equip works immediately; later unrelated
  power buys must preserve its selected variant. Standard/legacy builds keep
  their prior PowerBar behaviour. Reuse one resolver in side and rail callers.
- Lab entry from the title creates an isolated run, starts A=Rail/B=Arc and
  opens the real editor. Existing WeaponLabSession owns range/editor/real swaps.
  Core must not handle the same swap twice. Pause EDIT BUILD resumes into the
  editor with one pause owner; Apply/close restores correct play ownership.
- Exit/reset/retry/new-run/title transitions detach safely, retire old effects,
  restore options and preserve Continue/profile/history/replay/bestiary bytes.
  Keep isolation true through all cleanup facts; do not discover fusions or
  record lessons/scores/unlocks in the lab. Unsafe death offers lab recovery.
- Live supported archetype provider advertises only executable first-proof
  Mirror/Solar with validated evolution ids, never pending family definitions.

## Named proof and checks

`test_live_weapon_acquisition.gd`: actual main fresh opening, explicit Keep,
actual equip to active and parked slot, same-seed repeat and RNG preservation,
all 28 catalog ids executable, recurring eligible opportunity plus ordinary
draft and Mirror/Solar proof offers, one-time resume, JSON equipment identity,
power-buy interaction, real Tab swap and real tunnel return.

`test_weapon_lab_entry.gd`: actual title button entry; both builds fire/damage
through production systems; configure/apply/swap/reopen/reset/exit twice; actual
keyboard/pad controls and held-key release gate; pause edit ownership; bytewise
Continue/profile/history/replay isolation including Fusion discovery and kills;
normal campaign start/options after exit; safe/unsafe recovery stays in lab.

Parent runs new tests plus core/run/weapons/UI/tutorial/typing/rearview affected
suites. Render real 1280x720 entry/editor/game/exit and save screenshots. Human
experimentation remains a separate evidence gate. No worker engine/import/cache
execution or commits/push; shared handoff must explicitly release core lease.

## Fixture migration and regression findings (Astra)

The first affected pass after live wiring has 1,293/1,299 passing tests.
The named contract now also owns these fixture-only migrations, preserving all
existing behavioral assertions:

- `tests/core/test_main_scene.gd`: explicitly Keep the new opening offer before
  asserting that combat runs.
- `tests/run/test_run_loop_wiring.gd`: Keep opening/recurring weapon offers before
  following its existing upgrade/route/shop flow.
- `tests/typing/test_cel_typing_visibility.gd`: Keep weapon offers in its human
  fixture and bonus-to-draft transition; retain every Cel visibility assertion.
- `tests/bullets/test_player_bullet_tint.gd`: establish and restore procedural
  skin context in setup/teardown. Its original assertions assume no art skin;
  running it after real-main suites otherwise inherits protagonist textures.

The source lease also names `src/run/run_meta.gd`: keep first-proof archetype
cards in their authored draft acquisition path, preserving the existing shop
pool and prices. Adding the two cards had changed its seeded stock, selecting an
unaffordable first purchase in the existing shop regression. No price tuning.

New live lab checks initially passed 4 tests / 67 assertions. The broader run
exposed a test reliance on auto-fire settings; it now presses real Fire explicitly.
Acquisition's first run found immutable FamilyComposer cache invalidation; all
four WeaponBuild invalidation sites now replace the reference rather than mutate
the shared read-only plan. The next affected run must include these corrections.

## Verified live integration

The corrected affected run passed **1,437/1,437 tests, 88,782 assertions, 293
scripts** in 122.905 s (`/tmp/opencode/wi-access-affected-second.log`). Standalone
import `/tmp/opencode/wi-access-fourth-import.log` and the test log contain no
script/parse/load diagnostics. This includes eight actual-main acquisition tests,
four actual-main lab lifecycle/isolation tests, the Mirror/Solar campaign/rail
proofs, and weapons/integration/rearview/freeplay/core/run/UI/typing/bullets/audio/
tutorial folders. Existing shutdown reports of two ObjectDB instances/one resource
remain; this is not a zero-warning claim.

Rendered Compatibility evidence at 1280×720: `/tmp/opencode/wi-access-{title,
lab-editor,lab-range,opening,campaign-equipped}.png`. The editor and arena render
through actual main. The opening screenshot exposed a sector-banner overlap;
the offer now lives on its own layer 40 overlay and is being rechecked. Initial
render launcher static dependencies caused startup errors; the corrected dynamic
launcher completed with no script/load errors (`wi-access-render-second.log`).
Driver MSAA/VSync and shutdown warnings remain recorded.

First proof is now runtime-integrated, not merely standalone source. Remaining
program gates are the ten-identity expansion, real campaign evolution acquisition,
expanded modifier/audio runtime, six demonstrations, continuous campaign/balance
comparison, independent review and human play/listening. No release publication.

Final entry recheck: **5/5 tests, 79 assertions**, including actual keyboard Enter
and gamepad A, repeated lab exit and restoration of title deck/options before a
normal campaign. `/tmp/opencode/wi-access-final-input.log`. The final rendered
keyboard entry and opening overlay completed cleanly (`wi-access-render-final.log`);
the layer-40 screenshot now has no sector-banner overlap. These are automated
render/input checks, not human play/listening.
