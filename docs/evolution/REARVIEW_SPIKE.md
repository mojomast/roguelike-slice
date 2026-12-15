# EVO-CAM-1: rear-view architecture spike

## Decision

Build **C: a hybrid 3D environment with projected 2D gameplay entities** for the
first playable rear-view mode. Keep **A: deterministic logical depth projected to
scaled 2D sprites** as the low-end and web fallback. Do not pursue B, a fully 3D
gameplay scene, unless a later spike proves that its extra work buys something the
hybrid cannot provide.

A and C share `RailSpace`, `DepthProjector`, and `RailCollision`. The fallback
therefore changes presentation, not coordinates, collisions, cooldowns, seeded
random draws, or the run snapshot. B would introduce a second gameplay and
collision model, which is the principal risk to avoid.

## Existing constraints

- `GameWorld.step(dt)` advances the horizontal game at a fixed 1/60 s. Bullet
  positions and velocities already live in bounded CPU-side packed arrays;
  MultiMesh is presentation, not gameplay state.
- Existing weapons, fusion payloads, graze checks, and hitboxes consume 2D
  logical positions. A second PhysicsServer3D gameplay world would not be a
  drop-in replacement for this model.
- The desktop profile is Forward+, while mobile and web use Compatibility.
  Compatibility can render ordinary 3D geometry, but it does not provide the
  same HDR, post-processing, particle, or compute feature set. The web preset
  disables thread support, so neither design may depend on worker threads or a
  RenderingDevice.
- Existing entity art is side-view 2D art addressed through `SkinLibrary`.
  Rear-view presentation must not bypass that boundary or require a parallel
  set of gameplay balance data.
- Headless tests must exercise all gameplay math without a viewport, GPU,
  audio device, network, or wall clock.

## Comparison

| Criterion | A: logical depth + scaled sprites | B: full Node3D gameplay | C: hybrid environment + projected entities |
|---|---|---|---|
| Visual quality | Convincing arcade depth, but lighting, occlusion, and environment parallax remain hand-authored. | Best potential geometry, shadows, camera moves, and physical occlusion. | Real perspective environment and camera motion with the established readable ships, bullets, and effects. Less physically integrated than B, but substantially richer than A. |
| Complexity | Lowest: one pool, one projector, sprite scaling and sorting. | Highest: 3D assets, scene ownership, camera, PhysicsServer3D queries, 3D effects, and a second set of gameplay adapters. | Medium: one logical pool plus a 3D environment and a projected sprite presenter. Camera and viewport setup remain isolated in `RearViewMode`. |
| Collision accuracy | Exact for logical circles/boxes at a shared depth. A depth slab prevents attractive perspective overlaps at different depths from becoming false hits. | Potentially accurate true 3D collision, but reproducing tiny 2D hitboxes, beams, graze bands, and terrain semantics is error-prone. | Same exact logical collision as A. Projected sprites use the same focal transform, so shared-depth visual and logical overlap agree. Environment collision must use logical proxies rather than render meshes. |
| Weapon compatibility | Patterns need a depth convention and aim unprojection. Beams, rails, chain targets, and fusion rules can remain data-driven. | Poor drop-in compatibility: Vector2 paths, 2D raycasts, bullet areas, options, and weapon hit reporting all need translation or reimplementation. | Same adapters as A. Weapon slots, modifiers, fusion state, cooldowns, and scores stay in the snapshot; the mode does not fork weapon rules. |
| Web export | Strongest option: ordinary 2D drawing, bounded CPU arrays, no threads and no compute. | Highest bandwidth, shader, mesh-memory, and fill-rate risk; advanced Forward+ effects cannot be required. | Ordinary 3D works under Compatibility/WebGL, but viewport memory, overdraw, and shader variants need measurement. A is the automatic fallback when the C budget is missed. |
| Compatibility vs Forward+ | Nearly identical gameplay image; glow and post already have renderer profiles. | Two material/effect implementations are likely if the scene depends on clustered lighting, volumetrics, screen-space effects, or compute. | Use unshaded or simple lit environment materials on both renderers. Forward+ may add optional glow/lighting; Compatibility keeps the same silhouettes and aiming geometry. |
| Performance | Lowest GPU cost and easiest entity cap. Perspective sort and sprite count are explicit CPU costs. | GPU culling helps, but skinned meshes, shadows, 3D particles, and physics add costs and platform variance. | Medium and controllable: pooled projected entities, a bounded environment mesh budget, no per-entity physics nodes, and optional 3D decoration. No performance claim is accepted without captures on both renderers. |
| Transition quality | A zoom/turn illusion can be clear, but the environment cannot turn as convincingly. | Best camera continuity, with the greatest risk of control and target-readability discontinuity. | The environment can rotate into the rear view while HUD, ship identity, bullet language, and logical aim remain stable. A short crossfade can hide presenter swaps. |
| Asset needs | Existing sprites plus optional depth-aware backdrop layers and rear-view poses. | New ships, enemies, bosses, projectiles, terrain, UVs, materials, animation, and collision meshes. | Existing gameplay sprites plus a small modular environment kit and optional rear-view sprite poses. No new art is required for this spike. |
| Integration risk | Low and isolated, but it could become a separate ruleset if the adapter is weak. | High and cross-cutting across gameplay, content, VFX, UI, tests, and exports. | Medium and bounded by one scene and one snapshot transaction. The shared logical modules keep A and C from diverging. |

## Recommended presentation: C

`RearViewMode` owns its presentation scene and a `RailSpace`; it does not own or
wrap a `GameWorld`. The 3D environment is a `Node3D` observed by a `Camera3D`.
Gameplay entities remain pooled 2D presenters positioned and scaled by
`DepthProjector`. This is preferable to independent `Sprite3D` transforms for the
first implementation because the exact same projection drives both the visible
sprite rectangle and the collision parity tests.

A `SubViewport` is optional composition plumbing, not a second simulation. If the
scene needs a fixed-resolution 3D render or a crossfade, it can own a SubViewport
with its own 3D world and an explicit update mode. Its size and update rate are
quality settings. Gameplay continues to advance only from fixed-step calls. The
HUD stays outside the 3D world and is not filtered, lit, or scaled by the camera.

The Camera3D and `DepthProjector` must be configured from the same viewport size,
field of view, near plane, and horizon. Camera3D helpers such as
`unproject_position`, `project_position`, and `is_position_behind` are useful for
a later visual parity check, but they are not used by the headless gameplay math.
In particular, Camera3D's depth argument is camera-space depth, not an arbitrary
world Z coordinate; the adapter must make that conversion explicit.

The environment starts with unshaded/simple lit meshes and no screen-space or
compute dependency. Forward+ additions are cosmetic quality tiers only. On
Compatibility, reduced shadows, glow, particles, and viewport resolution must not
change entity positions or hit results. Billboarded `Sprite3D` entities can be
auditioned later, but only after their screen rectangles pass the same parity
checks as the projected 2D presenter.

## Fallback: A

A uses the identical entity arrays and projection result to place ordinary 2D
sprites over layered backdrop art. There is no Node3D requirement. It is selected
before entry on web/low-end profiles, and may be selected at a fixed-tick boundary
after a measured quality downgrade. A mid-tick presenter swap is forbidden.

Because the logical depth, near plane, sort order, aim unprojection, and collision
slab are shared, replays and cooldowns do not depend on which presenter is active.
Visual quality may change; the snapshot and random stream may not.

## RearViewMode adapter boundary

The coordinator's later WIRE ticket owns both sides of this boundary. This spike
defines the contract but adds no scene, autoload, EventBus signal, or GameWorld
reference.

```text
authoritative run -> immutable entry snapshot -> RearViewMode
                                                | fixed-step rail session
authoritative run <- validated result snapshot <- one finish path, exactly once
```

### Entry and result snapshot

The snapshot is a versioned Dictionary containing copies/arrays/scalars, never
live nodes, Resources that the mode can mutate in place, Callables, or object IDs.
Unknown versions are rejected before presentation starts. The coordinator remains
the sole writer to authoritative run state.

| Field group | Required contents |
|---|---|
| Identity | schema version, run/mode transaction id, seed, sector/level id, simulation tick, and authoritative time. |
| Weapon slots | ordered slot ids and levels, highlighted/cursor position, equipped weapon ids, active slot, option state, and per-slot/per-weapon cooldowns, charge, heat, and beam state needed for exact continuation. |
| Fusion | absorbed essence order and stacks, active recipe id, discovered/ignited state relevant to play, proc cooldowns, and weave/layer order and timers. |
| Health | lives, current health/shield hits, invulnerability and respawn timers, dash/bomb/parry charges and cooldowns, and alive/dead state. |
| Score | score, chain/combo, multiplier, graze progress, extend progress, and unbanked mode-local score separately identified. |
| Inventory | capsules/cursor, upgrades/relics and stacks, bombs/consumables, scrap, route rewards, and other run-local items. |
| Modifiers | complete evaluated rule values plus source sector/difficulty/accessibility modifiers; no implicit lookup of global settings during a tick. |
| Random continuation | run seed and the state or salt/cursor of every gameplay RNG stream the mode can consume. Cosmetic RNG stays separate. |
| Rail session | schema-versioned `RailSpace` contents when returning to the same mode, including next id, tick, ages, positions, velocities, radii, wander values, and RNG state. |

On exit, the mode returns the entry fields plus deliberate mutations. It does not
return a second copy of rewards already committed to the outer run. The
coordinator validates the transaction id and applies the result once. A stale or
duplicate result is rejected without changing score, inventory, or RNG state.

### Exactly-once return

Normal completion, player death/exit, and cancellation all call one private finish
function. A boolean latch and the transaction id make the first call the only one
that emits `rear_view_returned(result)`. Later calls are no-ops. Scene tree exit
does not emit a second result. The coordinator acknowledges application of the
result before the transaction id can be reused.

`RearViewMode` never reads or writes `GameWorld`, `RunController`, `WeaponSystem`,
CombatKit, autoload gameplay state, or another system's nodes. It receives input
intents and the entry snapshot, and emits presentation events and its one result.
This keeps ownership with the designated WIRE ticket and makes the mode testable
with dictionaries and a seeded RandomNumberGenerator.

## Logical math contracts

### RailSpace

Logical coordinates are **x lateral, y vertical (positive up), z depth ahead of
the ship**. Dense fixed-capacity arrays hold id, position, velocity, radius, age,
and seeded lateral wander. `step(dt, time, rng)` accepts exactly `FIXED_DT`, uses
the supplied absolute time and RandomNumberGenerator, and never reads a clock.
Spawn overflow and duplicate ids fail without changing the pool. Swap-removal and
random draws occur in slot order, making culling deterministic as well.

### DepthProjector

For focal length `f` in pixels, principal point `(cx, hy)`, and positive depth
`z`:

```text
scale  = f / z
screen = (cx + x * scale, hy - y * scale)
x      = (screen.x - cx) * z / f
y      = (hy - screen.y) * z / f
```

`cx = viewport_width / 2`; `hy = viewport_height * horizon`. If no explicit focal
length is supplied, `f = viewport_width / (2 * tan(horizontal_fov / 2))`.
Points closer than the near plane are not visible. Point visibility uses the
viewport rectangle plus a configured cull margin; radius-aware culling uses the
scaled screen radius. Unprojection requires positive depth.

Render order is far to near, with ascending integer id for equal depth. The sort
is stable for complete ties so pool order cannot introduce flicker. Sorting is a
presentation concern and never changes the logical arrays or RNG consumption.

### RailCollision

Sphere footprints are circles in x/y with depth extent equal to their radius.
Boxes are axis-aligned logical half-extents. Two shapes must overlap in x/y and
in a depth interval expanded by `depth_tolerance`; touching counts as overlap.
Sphere/box queries use the closest point on the box in x/y. This is deliberately
2.5D collision, not an approximate PhysicsServer3D substitute.

At equal z, both circles receive the same scale `f/z`, so logical circle overlap
`distance(a.xy, b.xy) <= ar + br` is equivalent to screen circle overlap using
radii `ar*f/z` and `br*f/z`. Axis-aligned boxes obey the same proof with half
width/height multiplied by `f/z`. Equal-depth agreement does **not** license hits
between different depth planes: perspective overlap there is expected and the
slab rejects it.

## Verification and remaining measurements

EVO-CAM-1's headless contract tests are:

- `test_project_and_unproject_round_trip`
- `test_near_plane_clip_cull_and_depth_sort`
- `test_hits_agree_with_on_screen_overlap`
- `test_simulation_is_deterministic_across_runs`

EVO-CAM-2 must add a playable scene and snapshot round-trip tests, compare
Camera3D output with `DepthProjector` on a set of known points, and capture the
same seed under Forward+ and Compatibility. It must measure CPU step time,
projection/sort time, draw calls, viewport memory, and frame p95 at a declared
resolution and entity cap. If C misses the agreed web/low-end budget, A is the
shipping presenter there; no gameplay fork or renderer-specific random behavior
is permitted.
