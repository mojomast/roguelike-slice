# BB-rail-weapon-review — independent weapon parity review

**Latest verdict (2026-12-16, final renderer re-review): approved for the
requested scope; no remaining substantive findings.** R1a–R1d's concrete
defect mechanisms are resolved. The earlier R2–R11 dispositions stand. The
supplied `rail-final-qa.log` collects and passes **584/584 tests**, including
all 28 weapon tests and both new trail regressions, with no script parse or
collection errors. This is source/log review approval of the perspective
adapter, not a claim of complete 2D VFX-graph or pixel-identical rendering.
See the final section for evidence and verification limits. Earlier findings
and superseded verdicts are retained as historical context.

## Initial review — scope and evidence

- Review subcontract of BB-rail-weapons; this worker owns only this report.
  Inspected `rail_weapons.gd`, all ten `rail_weapon_*.gd` helpers,
  `rail_arsenal_view.gd`, campaign/mode integration and
  `tests/rearview/test_rail_weapons.gd`, against the side-view weapon, pattern,
  fusion, weave, charge and presentation paths. Read the parent/runtime
  contracts and architecture/art/VFX guidance.
- Reviewed the working tree on 2026-12-15/16, including a final recheck of
  concurrent audio edits. SHA-256 prefixes: `rail_weapons.gd`
  `c3a9ea8c32be2b6b`; `rail_weapon_fire.gd` `cb64a1335e3c855e`;
  `rail_weapon_motion.gd` `688c53efa4b092d9`; `rail_weapon_fusion.gd`
  `18ca293356c15b84`; `rail_weapon_layers.gd` `52e0fec7ab2ef059`;
  `rail_weapon_layer_fx.gd` `055ea85b4396da4a`; `rail_weapon_style.gd`
  `32053b5899d17367`; `test_rail_weapons.gd` `bd57b78c3b369939`.
  Line references below refer to that working tree; other workers are still
  updating implementation and verification.
- Parent reports 38/38 rearview tests, six weapon-family screenshots and an
  all-five-level normal-campaign smoke returning alive. The supplied
  `/tmp/opencode/rail-weapon-first.log:93-104` confirms 38 passing tests, with
  exit diagnostics for two leaked ObjectDB instances and one resource still
  in use. Those diagnostics do not identify a cause or establish a rail-pool
  leak. Screenshots/smoke are parent evidence, not independently rerun here.
- No engine, import, test runner or commit was run. No implementation or test
  files were edited. Static inspection and arithmetic checks were used.

## Initial review — findings (superseded by re-review dispositions below)

### R1 · P1 — Preserve the actual weave look, not the combo label color

**Locations:** `src/rearview/rail_weapon_layers.gd:53-56,81-88`;
`src/rearview/rail_arsenal_view.gd:19-25,31-51`;
`src/rearview/rail_weapon_style.gd:12-34`.

Every named weave gets `combo.color` and the ordinary `bullet_player` sprite.
All **14** shipped combo resources have the identical gold
`Color(1, 0.82, 0.35, 1)`. Thus different elemental builds lose their source
colors and signatures as soon as their mix resolves to a name. Side view uses
`WeaveLook.resolve()` to retain separate element head/tail/spark colors,
weapon shapes, motion markers and combo/recipe signatures
(`src/vfx/weave/weave_look.gd:36-94`, `weave_strokes.gd:7-90`,
`weave_fx.gd:82-89,145-161`). Sharing composition data does not preserve that
appearance when none of this resolved look reaches the rail renderer.

The same presentation reduction also discards authored muzzle/impact flipbook
keys in favor of circles/rings, uses a fixed gray missile trail, and turns
lightning into straight target-to-target lines. `RailWeaponStyle.effect()`
extracts only a color, key and lifetime for the visual primitive. These are concrete
identity losses, beyond the expected change to perspective.

**Action/check:** carry the shared resolved look and relevant authored effect
metadata into projection. Add a side/rail comparison such as
`test_named_weaves_preserve_resolved_element_colors_and_signatures`; compare
contrasting named builds and an unnamed mix in captures, including muzzle,
impact and trail animation. The current assertion at
`tests/rearview/test_rail_weapons.gd:251` enshrines the wrong gold source.

### R2 · Addressed in source — Replay the sound hooks embedded in VfxDefs

**Current locations:** `src/rearview/rail_weapon_fire.gd:47,76,148-151`;
`src/rearview/rail_weapon_style.gd:59-113`.

The initially reviewed code emitted only `WeaponDef.sound`, but **none
of the 28 shipped weapon resources sets that field**. Their firing cues are
embedded `sound` blocks: `muzzle_shot.tres:19-22` requests `shot`,
`laser_beam.tres:30-32` requests `laser`, `chain_arc.tres:31-34` requests
`zap`, and `rail_shot.tres:70-72` requests `rail` (all under
`data/vfx/defs/`). The initial rail style/primitive path did not execute these
blocks, losing the normal firing cues even though kill/swap sounds could
still play.

Side firing starts those VfxDefs (`src/weapons/weapon_system_fire.gd:50-58,
85-86,150,181`), whose `src/vfx/blocks/sound_block.gd:8-11` emits the hook.
That original gap was a P1 parity finding.

**Concurrent correction:** the implementation added `firing_sound()`/`effect_sound()`,
VfxDef hook/pitch/jitter extraction, throttling and audio-clock reset. The
blank `WeaponDef.sound` path now reaches the embedded hooks, so the blanket
silent-weapons finding is withdrawn for this snapshot. New tests at
`tests/rearview/test_rail_weapons.gd:301-356` cover laser cadence/release/rebind,
rail firing/explicit override, and missile impact pitch. These were inspected,
not run here, and postdate the supplied 38-test baseline.

**Remaining verification:** listen to matched captures and compare lifecycle
semantics. The new rail beam replays its cue on a 0.12-second throttle;
side `tick_beam()` starts it when creating the VFX handle. Bounded request
count alone does not prove identical onset/release/restart behavior.

### R3 · P2 — Lethal woven hits suppress elemental chains and reactions

**Locations:** `src/rearview/rail_weapon_layers.gd:123-125`;
`src/rearview/rail_weapon_layer_fx.gd:46-67`.

Base damage is applied before `elements()`. Actual
`CampaignFlight.damage_target()` synchronously despawns a killed target
(`src/rearview/campaign_flight.gd:243-260`), so the existence guard at
`rail_weapon_layer_fx.gd:48-49` drops the whole elemental payload on a lethal
base hit. A shock-bearing shot that kills its first drone never chains from
that element to adjacent drones; an element pair on the killing shot never
produces its reaction splash/children. Behavior-chain and ordinary trigger
processing later in `impact()` are separate and do not replace those losses.

Side `LayerSim._impact()` calls `apply_elements()` after base damage without
that existence gate (`src/weapons/layers/layer_sim.gd:178-193`;
`layer_sim_fx.gd:9-28,160-188`). It can still resolve effects around the
contact even when the original victim dies.

**Action/check:** retain contact/element context for post-hit effects while
avoiding persistent status racks on dead targets. Add
`test_lethal_weave_hit_still_chains_and_reacts` using synchronous removal and
a neighboring survivor; assert the specific reaction and neighbor damage.

### R4 · P2 — Center-only splash tests can miss the guardian just struck

**Locations:** `src/rearview/rail_weapon_fusion.gd:110-114`;
`src/rearview/rail_weapon_layers.gd:149-152`;
`src/rearview/rail_weapon_motion.gd:125-129`.

Area effects compare distance to target **centers**, omitting their collider
radii. The guardian has radius 1.25 (`campaign_flight.gd:191-199`); the
stock shot has radius `6 * 0.025 = 0.15`. A frontal swept contact is therefore
1.40 units from the guardian center. A single Blast essence reaches only
`54 * 0.025 = 1.35` (`data/fusion/essences/blast.tres:15`). A Boomstick hit
on a surviving exposed guardian can consequently lose its Blast damage
against that very guardian.

Side `FusionPayloads._blast()` deliberately includes the struck enemy and
uses collider overlap via `WorldContext.targets_near()`
(`src/weapons/fusion/fusion_payloads.gd:226-237`;
`src/components/world_context.gd:96-110`). Weave explosions have the same
center-only shrinkage. Missile splash explicitly includes its triggering
target, but still excludes neighboring hulls whose surfaces overlap the blast.

**Action/check:** use sphere-overlap semantics consistently for area damage.
Add `test_blast_damages_struck_large_guardian` and
`test_splash_reaches_neighbor_hull_with_center_outside_radius`, asserting
exact damage on a stationary exposed guardian and a boundary neighbor.

### R5 · P2 — Exhausted weave budgets consume hits without dealing damage

**Locations:** `src/rearview/rail_weapon_motion.gd:70-88`;
`src/rearview/rail_weapon_layers.gd:116-118`.

`collide()` marks the target hit before calling `impact()`, then consumes
pierce or removes the projectile regardless of whether `impact()` did any
work. After DOT/reaction/earlier-shot processing exhausts the 24-event budget,
later woven contacts silently disappear or permanently skip their target.
Side `LayerSim._collide()` checks its budget before recording a hit or
consuming the shot (`src/weapons/layers/layer_sim.gd:152-175`). This changes
damage under dense builds rather than merely limiting work per tick.

**Action/check:** defer unprocessed weave contacts without consuming hit or
pierce state. Add `test_exhausted_weave_budget_does_not_consume_contact`,
then replenish the budget and verify a still-overlapping shot can hit once.

### R6 · P2 — Outer fixed options lose their shots at the tunnel bounds

**Locations:** `src/rearview/rail_weapon_options.gd:53-56`;
`src/rearview/rail_weapon_motion.gd:52-60`.

Four fixed options are placed at Y offsets ±0.85 and ±1.70, using the
side-view 34-pixel spacing. The projectile culler instead uses the player's
±1.15 Y limit scaled by depth (`rear_view_mode.gd:26-30`). For a centered
ship at Z=4 aiming at Z=18, a stock 920 px/s outer-option shot reaches
approximately `(Y=1.654, Z=4.381)` on its first movement tick. Its allowed
Y is only `1.15 * 4.381 / 4 = 1.259`, so `bounce()` removes it before it can
approach a target. Near a player boundary, even an inner option can be affected.

**Action/check:** make valid option origins and projectile bounds agree while
preserving the intended formation. Add
`test_four_fixed_options_keep_forward_shots_alive`; step beyond creation and
check each origin's shot at center and at the hull limits. The existing option
test uses only two options and checks only the spawn tick
(`tests/rearview/test_rail_weapons.gd:104-124`).

### R7 · P2 — A tunnel swap can spend the one-volley bonus twice

**Locations:** `src/rearview/rail_weapons.gd:148-150,261-282`;
`src/rearview/rail_weapon_layers.gd:75-78`;
`src/core/run_controller.gd:641-646`.

The real swap transaction sets the suspended side `weapons.swap_volleys` to
one. Rail independently sets its own `swap_volleys` to one and consumes only
that copy. Closing rail does not reconcile them. Swap in the tunnel, fire
the boosted weave volley, then return: the first side-view volley receives
another 1.65× elemental boost from the same swap
(`src/weapons/layers/weave_presenter.gd:60-69`,
`src/weapons/weapon_rack.gd:10,65`). This is live swap state, unlike the
deliberately suspended side-world firing clocks.

Repeated tunnel swaps also pass the frozen side `weave.compact()` summary to
`commit_swap()` (`run_controller.gd:641-642`, `weapon_rack.gd:49-51`), while
only rail rebuilds its current weave. A later swap can park the entry gun's
summary on the other slot.

**Action/check:** give swap bonus consumption and parked build summaries one
authoritative handoff. Add `test_tunnel_swap_bonus_is_spent_once_across_return`
and an A→B→A summary check with different weaves. The existing swap test
does not fire/consume the bonus or resume side-view firing.

### R8 · P2 — Spread missile fragments use a stale, nonorthogonal basis

**Locations:** `src/rearview/rail_weapon_motion.gd:131-135`;
`src/rearview/rail_weapon_fire.gd:204-208`.

The spread burst passes the missile's **current** velocity direction alongside
its **launch-time** `side`. Steering makes these vectors nonorthogonal.
`launch()` then combines them with sine/cosine without normalization, so the
six fragments have distorted angles and unequal initial speeds; turning
toward the original side axis can nearly collapse the burst to a line.
Side `_burst()` produces six evenly spaced unit headings and `_spawn()`
normalizes them (`src/weapons/missile_swarm.gd:98-101,192-197`).

**Action/check:** construct an orthonormal burst plane from the current
heading. Add `test_steered_spread_missile_fragments_have_equal_speed_and_spacing`
with substantial steering before impact; check all six velocities, not just
positive splash damage.

### R9 · P2 — Base weapon status effects disappear, including laser burn

**Locations:** `src/rearview/rail_weapon_fire.gd:85-92`;
`src/rearview/rail_weapons.gd:228-240`.

Rail applies direct damage and fusion reports but no equivalent of side
`world.report_status()`. Side laser hits call it every damage tick
(`src/weapons/weapon_system_fire.gd:104-109`), refreshing a 2 DPS, one-second
burn (`src/combat/combat_feel.gd:16-17,172-181`). A surviving laser target
therefore takes less sustained damage in rail and no burn after release.
Arc's shock/slow/secondary-chain callbacks are also absent. Local weave
element racks do not implement these base-weapon essence effects.

**Action/check:** implement the corresponding status behavior against rail
targets without advancing the suspended side world. Add
`test_laser_burn_damage_continues_after_release` and an arc-status differential
check. The runtime note acknowledges suspended CombatFeel callbacks, but that
does not make the resulting weapon damage behavior equivalent.

### R10 · P2 — Normal exit bypasses beam/charge cancellation

**Locations:** `src/rearview/rear_view_mode.gd:156-161,266-267`;
`src/rearview/rail_weapons.gd:99-103`.

`RailWeapons.step()` has a non-ACTIVE cleanup branch, but normal integration
calls it only inside the ACTIVE session tick. The last active tick can publish
a held beam or charge, then request EXIT. No later call reaches that cleanup
branch; presentation continues drawing the frozen primitives
(`src/rearview/rear_view_presenter.gd:123-124`) until
`CampaignTunnel.abort()` closes them after DONE (`campaign_tunnel.gd:37-39,
114-119`). The normal exit lasts 0.65 s (`rear_transition.gd:8`).

**Action/check:** cancel held effects at the ACTIVE→EXIT boundary. Add
`test_campaign_exit_cancels_held_beam_and_charge_before_done` through
`RearViewMode.step()`, asserting cleanup on the first EXIT frame. Calling
the runtime directly with a non-ACTIVE phase does not cover this integration.

### R11 · P2 — Woven chain damage changes when few targets remain

**Locations:** `src/rearview/rail_weapon_layer_fx.gd:97-112`.

Rail keeps every visited target in a set. Side woven chains exclude only
the immediately previous target (`src/weapons/layers/layer_sim_fx.gd:97-111`).
With two surviving nearby enemies and more than one requested hop, side can
return to an earlier victim with the decayed damage; rail stops once all
distinct targets have been visited. This lowers sparse-encounter damage and
is explicitly listed as an adaptation in the runtime note. It is distinct
from base CHAIN guns, whose side implementation already prevents repeats.

**Action/check:** preserve the side weave hop policy, or obtain an explicit
cross-mode behavior change. Add
`test_weave_chain_matches_side_hops_with_two_surviving_targets`, comparing
the ordered hit/damage sequence rather than merely unique target count.

## Initial review — pool, charge and validation conclusions

- **No confirmed unsafe-removal/pool-reuse defect found** in the reviewed
  paths. Motion/effect/options removals iterate backward; weapon target IDs
  are a separate snapshot and each query resolves current slots. Pool acquire
  resets the inspected mutable fields, release clears nested hit/element/
  trigger state and references, and excess spawns are rejected. Split/fragment
  children append to pools without invalidating earlier reverse-loop indices.
  This is a source-inspection result, not a stress-test or leak diagnosis.
- **The earlier dedicated-charge concern is withdrawn.** Current
  `rail_weapon_fire.gd:56-72` uses CombatKit's dedicated shot/speed/spread;
  `rail_weapons.gd:72-88,166-214` has local staged charge and heat handling,
  and entry copies cooldown/spin/heat state. Charge cancellation on pause,
  swap and close is present. R10 concerns the actual exit call path. Existing
  coverage still lacks dedicated charge on a beam, a staged/manual matrix,
  overheated release and a real pause/resume/return lifecycle.
- The damage double at `tests/rearview/test_rail_weapons.gd:10-21` never
  reduces HP or removes a target. It cannot expose R3 or validate kill-trigger
  cleanup. The named-weave loop at lines 236-257 checks plan count, gold color,
  some successful damage and capacity caps, not exact elemental reactions or
  hop semantics. Missile coverage at lines 174-190 does not exercise a
  steered spread burst or collider-boundary splash. These explain why the
  supplied passing suite does not resolve the findings.
- Parent follow-up should own the fixes and proposed regressions, run the
  ticket's rearview/touched-subsystem checks, and compare matched side/rail
  builds with audio and moving effects. Existing six-family screenshots and
  alive-return smoke are useful integration evidence, but do not establish
  composed-build parity. Final CI remains the parent's responsibility.

## Initial handoff status

Review/report complete. Ten findings remain open; the original missing-audio
finding was corrected in concurrent source and still needs execution evidence.
Implementation changes and regression execution are outstanding. The prior
transport queue overflow prevented the first report write; this file is the
completed handoff. No engine failure was produced by this reviewer.

## Re-review — 2026-12-16

This pass inspected the shared-tree corrections, fourteen new runtime
regressions, the real Campaign EXIT regression, `RailArsenalView` and the new
`RailWeaveCanvas`. Only this report was edited. No engine, import, tests or
commit were run by this reviewer.

### Verification correction: the first green summary skipped the weapon suite

`/tmp/opencode/rail-review-fixes.log:8-36` reports a parse error at
`tests/rearview/test_rail_weapons.gd:567`, then explicitly ignores that script.
The initially inspected shared-tree line called
`runtime.payloads.config.configure([&"blast"], 1.0, 0)` with three arguments;
`src/weapons/fusion/fusion_payloads.gd:63` requires four, including `gap_mult`.
This was a **P1 test-collection blocker**, not a failed behavioral assertion.

The log's 28/28 summary covers eight other scripts, not the 28 tests in the
weapon file. None of the fourteen new weapon regressions ran in that log.
The Campaign EXIT regression did run and pass at log lines 47-48.

**Resolved during re-review:** the author added the fourth argument (`1.0`).
The later `/tmp/opencode/rail-review-actual.log:51-80,110-117` explicitly
collects all 28 weapon tests and reports **56/56 tests, nine scripts, 6,112
assertions**. The fourteen new runtime regressions and the actual Campaign
EXIT test are included. This is inspected execution evidence supplied by the
parent's run, not a run performed by this reviewer. The log still reports two
ObjectDB instances and one resource in use at exit; no cause is established.
The headless pass does not exercise drawing: `rear_view_presenter.gd:59-64`
disables rendering headless. Renderer captures remain outstanding.

### Disposition of the original findings

| Finding | Current disposition and source evidence |
|---|---|
| R1 | **Partially addressed.** `rail_weapon_style.gd:20-47,74-102` publishes full effect blocks and resolved look snapshots; `rail_weapon_layers.gd:40-57,149-182` carries them into shots/children. Catalog assertions now compare resolved colors. Renderer issues remain below. |
| R2 | **Original missing-hook defect remains addressed.** Authored firing/impact hooks are dispatched, and the later log includes passing audio regressions. Matched audio/cadence verification remains outstanding. |
| R3 | **Addressed in source.** `rail_weapon_layer_fx.gd:46-71` executes the lethal contact's elemental chain/reaction, then removes the dead rack. Tests at `test_rail_weapons.gd:485-534` now remove victims synchronously and assert neighbor damage, reaction children and look retention. |
| R4 | **Addressed in source.** `rail_weapon_space.gd:54-55` includes collider radius; fusion blast (`rail_weapon_fusion.gd:110-114`), weave explosion (`rail_weapon_layers.gd:141-146`) and missile splash (`rail_weapon_motion.gd:135-144`) use overlap semantics. Tests at lines 537-573 cover the guardian and boundary neighbor; the latter's collection error was corrected. |
| R5 | **Addressed in source.** `rail_weapon_motion.gd:77-86` checks weave budget before recording contact/phase/pierce state, including each subsequent contact. Lines 576-598 test budget exhaustion and later consumption of a still-overlapping contact. |
| R6 | **Addressed in source.** `rail_weapon_motion.gd:53-74` expands the launch corridor using the actual origin. Lines 601-624 test four fixed options at center and all four hull-limit corners, twenty movement ticks after spawning. |
| R7 | **Addressed in source.** `rail_weapons.gd:46-52` forwards bonus consumption to the live side counter; lines 164-171 publish the current build summary. Tests at lines 680-730 exercise the real swap transaction, spent/unspent grants, side volleys after close and A→B→A summaries. |
| R8 | **Addressed in source.** `rail_weapon_motion.gd:145-151` constructs the burst plane from the steered heading; `rail_weapon_fire.gd:211-234` orthogonalizes and normalizes launch vectors. Lines 627-654 check substantial steering, six fragments, equal speeds and angular spacing. |
| R9 | **Addressed in source.** `rail_weapon_status.gd:25-76` uses shared StatusEffects/CombatFeel values; direct beam/rail/chain/missile paths report status. Lines 733-792 test post-release burn and compare arc status state against actual CombatFeel. Shock/slow intentionally add no secondary damage or motion constraint, matching the side implementation. |
| R10 | **Addressed; supplied integration test passed.** `rear_view_mode.gd:162-163` calls the non-ACTIVE cleanup after the exit request; lines 175-177 close on finish. `test_campaign_tunnels.gd:161-185` reaches EXIT through the actual campaign and verifies the held beam is gone before DONE. It asserts an empty charge pool but does not first create a held charge. The same cleanup branch cancels charge in source. |
| R11 | **Addressed in source.** `rail_weapon_layer_fx.gd:109-119` retains only the immediately previous hop and uses hull-overlap acquisition. Lines 795-831 compare the ordered four-hit A/B sequence and decayed damage against actual LayerSimFx/CombatSpace. |

For R3–R11, source verification and the later passing regression evidence
close the original defect mechanisms. No additional confirmed runtime/pool-reuse
regression was found in this pass. Renderer parity remains open as detailed below.

### R1 renderer issues at the first re-review (resolved in the final pass below)

#### R1a · P2 — RailWeaveCanvas drops the elemental core shape

`src/rearview/rail_weave_canvas.gd:27-31` treats every `mode >= 4.0` as
the same four-point diamond. It never decodes the element mask carried by
`mode - 4`. Calling shared `WeaveStrokes.dart()` does not preserve the resulting
look when its `batch.core()` output is replaced this way. Side
`assets/vfx/shaders/weave.gdshader:26-58` uses that mask for burn deformation,
electric breaks, ice facets, poison lobes, bleed cuts and the dark void lens.
The hidden inherited MultiMesh/shader does not render these replacement draw
commands on the parent view. Colors and decorative strokes now survive, but
the characteristic elemental core still does not.

**Action/check:** preserve the shared core/shader semantics in the projected
batch, or implement their equivalent explicitly. Compare burn, freeze, void
and a mixed-element shot at the same projected scale, in normal and reduced
motion. A metadata equality test cannot detect this rendering loss.

#### R1b · P2 — Beam and ripple branches ignore their resolved look

`src/rearview/rail_arsenal_view.gd:34-35` resolves the primitive's snapshot,
but lines 51-55 always draw beam/rail/ripple using `p.color`, which remains
the VfxDef-derived color from `RailWeaponStyle.apply()`. Unlike projectile
and arc branches, they never consume the resolved look. For example, changing
a laser build's elemental palette changes the carried snapshot but leaves
its ribbon on the original VfxDef palette.

Side `src/vfx/weave/weave_fx.gd:145-160` applies the resolved head tint to
laser/rail/ripple VFX; `weave_playback.gd:114-117` also gives ripples a
look-colored accent. Publishing `p.look` alone does not reproduce either.

**Action/check:** consume the snapshot in these render branches, including
in-flight effects from a previous build. Compare contrasting elemental
laser/rail/ripple builds before and after a swap, rather than only checking
that their metadata differs.

#### R1c · P2 — Expired flipbooks restart through the fallback branch

`src/rearview/rail_arsenal_view.gd:77-90` sets `animated` only while a
flipbook's authored time window is active. Once that window ends, it draws
the same `p.asset_key` again using the whole VfxDef lifetime. For shipped
`hit_spark`, the flipbook lasts 0.18 s but the effect lasts 0.4 s
(`data/vfx/defs/hit_spark.tres:40-45,75`). At age 0.20 the four-frame strip
therefore reappears at frame 2 after already reaching its last frame, and
lingers until 0.4 s. Delayed-only flipbooks likewise enter the fallback before
their delay has elapsed. The fallback also uses the small generic contact
radius instead of the authored flipbook size, causing a size discontinuity.

**Action/check:** distinguish absent metadata/art from an authored block
that is not currently active. Preserve each block's own fade/tint/blend and
aspect ratio as well: lines 87 and 142 currently apply the aggregate effect
tint/fade to a square, whereas `src/vfx/blocks/flipbook_block.gd:37-44,58-65`
uses block color/fade and the frame aspect ratio. Verify samples before delay,
inside the interval and after expiry for `hit_spark` and a delayed block.

#### R1d · P2 — Missile trails do not follow or outlive the missile path

`src/rearview/rail_arsenal_view.gd:118-131` reconstructs six straight segments
from the missile's current velocity. After a turn, the entire smoke wake
rotates to the new tangent rather than remaining on the traveled path. It
also vanishes with the missile because no trail record survives its primitive.
The authored `points`, `spacing` and `core_points` settings are not consumed.

Side `src/vfx/blocks/line_trail_block.gd:49-89` records world positions into
a bounded history and drains that history after stop. The shipped missile
trail requests 24 points and a six-point core
(`data/vfx/defs/missile_trail.tres:13-16`). Its colors are now consumed, which
fixes the old universal-gray issue, but its motion and lifecycle are not.

**Action/check:** use bounded history with a stable shot generation/identity
and a bounded retiring-trail lifetime. Verify a sharply steered missile,
impact, and immediate pool-slot reuse; an old trail must neither rotate with
the new velocity nor attach to the recycled missile.

### RailWeaveCanvas lifecycle, coordinates and reduced-motion checks

- **Ownership/bounds:** `rail_arsenal_view.gd:15-21` creates one hidden child
  per presenter, not per projectile. It is owned by that presenter and freed
  with the scene. The source rechecks instance validity, clears `_order` and
  clears the temporary `view` reference after drawing (lines 99-100).
  `_write()` checks the inherited CAP before issuing drawing commands; no
  unbounded per-projectile node growth or retained pooled-record reference
  was found. Its inherited MultiMesh remains hidden and unsubmitted, so it
  cannot supply the missing shader behavior described in R1a.
- **Coordinate handoff:** the shared strokes/sigils receive projected logical
  screen coordinates and draw directly onto the presenter. The presenter
  resets its transition transform before actors/weapons
  (`rear_view_presenter.gd:119-124`); `round_shot()` also restores the draw
  transform. No confirmed double-projection or inherited child-transform
  error was found. Authored flipbook/trail sizes use the uniform rail-unit
  conversion before projection. R1c and R1d concern their actual timing/path
  semantics rather than that conversion.
- **Reduced motion:** the adapter passes reduced mode into `WeaveBatch.begin()`;
  its inherited implementation sets clock to zero, quiet to true and detail
  to false (`src/vfx/weave/weave_batch.gd:35-40`). Sigil time is explicitly
  zero in reduced mode (`rail_arsenal_view.gd:91-98`), and the canvas omits
  its extra line halo when quiet. Thus the shared stroke/sigil cosmetic
  phase is frozen while gameplay positions continue moving. No separate
  reduced-motion lifecycle defect was confirmed in these paths. This does
  not establish visual equivalence for the missing core field or flipbooks.

### Reviewed snapshot and final handoff

Final inspected SHA-256 prefixes:

| File | Prefix |
|---|---|
| `src/rearview/rail_weapons.gd` | `43d39bceefeda7d3` |
| `src/rearview/rail_weapon_fire.gd` | `2ba285e9eae7a645` |
| `src/rearview/rail_weapon_motion.gd` | `8e9ca29a3d389a33` |
| `src/rearview/rail_weapon_layers.gd` | `d4c2ecebb82cea30` |
| `src/rearview/rail_weapon_layer_fx.gd` | `ad8a4cb286ead55a` |
| `src/rearview/rail_weapon_status.gd` | `6e2ad702918409d0` |
| `src/rearview/rail_weapon_style.gd` | `500f5b6bdb0d2e82` |
| `src/rearview/rail_arsenal_view.gd` | `bfab7405cd5d3f26` |
| `src/rearview/rail_weave_canvas.gd` | `b36e3f750c3ee84e` |
| `src/rearview/rear_view_mode.gd` | `3057a0fc52b77114` |
| `tests/rearview/test_rail_weapons.gd` | `f40cec2f0ba25fbe` |

**Handoff:** R3–R11 are closed by source review plus the later passing runtime
regressions. R1 remains open for R1a–R1d and matched moving captures. The
test-collection blocker was corrected and is no longer an open source issue.
The report records the earlier false-green evidence so it is not reused as
proof. Latest renderer output and final CI remain parent-owned. This reviewer
changed documentation only and performed no engine/import/test execution or commit.

## Final renderer re-review — 2026-12-16

**Verdict: approve the requested fixes. No remaining substantive defect was
found in this pass.** The review covers R1a–R1d, the new trail history and pool
serial, and the revised batch/cockpit lifecycle, coordinates and reduced-motion
handling. The previously verified R3–R11 gameplay fixes remain closed.

### Resolution evidence

- **R1a — resolved.** `src/rearview/rail_weave_canvas.gd:1-4` now inherits
  `WeaveBatch` without overrides. `src/rearview/rail_arsenal_view.gd:16-21,104`
  creates a visible batch, begins it and submits its buffer. Thus
  `src/vfx/weave/weave_batch.gd:19-32,43-47,69-94` supplies the actual shared
  shader and element-mask custom data, rather than replacement diamonds.
  The head/tail field, elemental deformation, shared strokes and sigils all
  reach the same shader implementation as side view.
- **R1b — resolved.** `src/rearview/rail_arsenal_view.gd:35-37,51-59` consumes
  each beam/rail/ripple primitive's resolved look and multiplies its source
  color by `look.head.lerp(Color.WHITE, 0.33)`, the head-tint expression in
  `src/vfx/weave/weave_fx.gd:147-160`. A populated primitive snapshot is
  reconstructed independently of the current main look (lines 107-119), so
  in-flight effects retain their launch-build palette after a swap. This
  closes the ignored-snapshot defect; perspective ribbon geometry remains
  an intentional adaptation.
- **R1c — resolved.** `src/rearview/rail_arsenal_view.gd:81-94` sets the
  authored-flipbook-present flag before filtering by delay/duration. Before
  the interval and after expiry, the block draws nothing and suppresses the
  generic asset-key fallback. The reported `hit_spark` restart at age 0.20 s
  and premature delayed-flipbook playback can no longer take that branch.
  Active blocks still use their own duration, key, size and scale range.
- **R1d — resolved.** `src/rearview/rail_trail_view.gd:6-58` owns at most 128
  trail records with fixed 24-point histories. It records actual positions,
  samples at most once per weapon clock value, and indexes paths by acquire
  serial rather than recycled dictionary identity. Expiry is based on time
  since last observation and authored lifetime. Lines 61-83 draw the recorded
  bends with authored smoke/core colors, widths and core-point count, fading
  a detached path until expiry. `src/rearview/rail_weapon_pool.gd:17-23,83-100`
  increments the serial on acquire and does not reset it on release/clear.
  A reused missile slot therefore cannot inherit a detached predecessor's
  trail. The renderer samples and draws these paths each redraw
  (`src/rearview/rail_arsenal_view.gd:22-23`).

### Lifecycle, coordinates and reduced motion

- One shared batch is a scene-owned child at z=1; the scene-owned cockpit is
  z=2 (`src/rearview/rear_view_presenter.gd:67-71,134-138`). Ship, reticle and
  instruments now draw through that cockpit node, above the shader batch.
  Both child transforms are identity; projected logical-screen positions
  remain in the presenter's coordinate system. The parent's temporary
  transition draw transform is reset before weapons (lines 126-131), and
  the ship's draw transform is reset before the reticle (lines 298-312).
- The inherited batch retains its fixed command cap. `submit()` sets visible
  instance count even when zero, so an empty frame does not retain the prior
  frame's shader geometry. Trail records keep copied positions and metadata,
  not references to mutable pooled missile records. The campaign creates a
  fresh mode/presenter on entry and frees its overlay on return/abort
  (`src/rearview/campaign_tunnel.gd:37-52,182-193`), containing both batch
  and trail lifetimes. No additional resource-retention defect was identified.
- Reduced motion still enters the shared `WeaveBatch.begin()` path with
  phase zero, quiet true and detail false; `submit()` now sends that frozen
  phase to the actual shader. Combo/recipe sigil time is also held at zero
  (`src/rearview/rail_arsenal_view.gd:95-102`). Gameplay positions and their
  recorded wakes remain readable. No new reduced-motion defect was found.

### Supplied verification and limits

`/tmp/opencode/rail-final-qa.log:43-46` explicitly collects and passes
`test_missile_trail_keeps_turn_then_fades_after_impact` and
`test_recycled_missile_does_not_reuse_detached_trail_identity`. These assert
the retained bend coordinates, detached survival/expiry and distinct histories
after pool reuse (`tests/rearview/test_rail_presentation.gd:4-39`). They do not
render pixels or assert intermediate fade alpha; the fade formula was inspected
in source. Lines 57-86 collect and pass all 28 weapon tests, and lines 10-19
include the real Campaign EXIT test.

The final totals at lines 1213-1220 are **140 scripts, 584/584 tests and 24,383
assertions** across rearview, weapons, skins, audio and VFX. Counting the
individual named entries agrees with 584. No parse errors or ignored scripts
were found. The log contains art-fallback/unknown-hook diagnostics and repeats
the earlier two-ObjectDB/one-resource shutdown diagnostics; it does not identify
their cause or establish a rail leak.

This pass ran no engine, import, test runner or commit and changed only this
report. Headless results do not validate the new drawing path, because
`src/rearview/rear_view_presenter.gd:60-65` disables it headless. Final rendered
capture/export/CI verification remains parent-owned. No new visual capture was
reviewed in this final pass.

The adapter still uses projected billboards/ribbons, aggregate effect tint/fade
and a fading recorded wake. It does not reproduce every side-view particle,
material/blend, per-block fade or distortion operation. Those are documented
presentation limits, not reopened gameplay findings or an identical-pixel
acceptance requirement. The reviewed identity, timing, history and reuse defects
above are closed without claiming full VFX-graph equivalence.

### Final inspected snapshot

| File | SHA-256 prefix |
|---|---|
| `src/rearview/rail_weave_canvas.gd` | `3a46ae3b0df25b0b` |
| `src/rearview/rail_arsenal_view.gd` | `3776f732db3c15e3` |
| `src/rearview/rail_trail_view.gd` | `a993e4647d521556` |
| `src/rearview/rail_weapon_pool.gd` | `fd96abc0792f4f5d` |
| `src/rearview/rear_view_presenter.gd` | `eb4a38a7097784f8` |
| `tests/rearview/test_rail_presentation.gd` | `4bde7c79bc4f673d` |

**Final handoff:** no additional implementation request from this review.
R1a–R1d are closed; the existing gameplay and audio findings retain their prior
resolved dispositions. Parent owns the remaining presentation/release checks.
