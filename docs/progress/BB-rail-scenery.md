# BB-rail-scenery — perspective environment

Subcontract of BB-rail-weapons. Own `src/rearview/rail_scenery.gd` and its UID,
optional `src/rearview/reef_passage.gd`, `tests/rearview/test_rail_scenery.gd`
and its UID, and this note. Parent owns presenter integration and validation.

## Contract

- `RailScenery.setup(theme: String, art: SkinDef)` caches region artwork.
- `draw(view: Node2D, projector: DepthProjector, distance: float,
  player: Vector3, route: String, reduced: bool)` draws the environment inside
  the caller's existing transform, without changing that transform.
- Solid textured walls, longitudinal rails, thick portals and distance haze use
  one world-space depth projection. Forward movement is distance-driven.
- All five regional sets resolve through SkinDef keys; open, conduit and
  maintenance routes differ in enclosure, scenery layers and lighting.
- Cosmetic only; keep the player lane clear and use bounded geometry/resources
  suitable for Compatibility. Reduced motion removes camera sway/parallax and
  slows environmental travel.
- Named checks in `test_rail_scenery.gd`: region/route art resolution, immutable
  art setup, continuous world-space bay clipping, and lane clearance.
- Parent runs the import, rearview tests and visual captures centrally.

## Progress

Implemented `RailScenery` (plus UID), with a fixed nine-bay depth window,
near/far clipping, cached projected corners and grouped solid/texture passes.
Wall UVs remain attached to their world bay through clipping. Portal textures
are sampled onto solid frame faces and recessed throats rather than stretched
as enormous foreground rings. Four restrained longitudinal rails, sparse
lamps and a cached radial haze texture supply depth without screen-read passes,
additional scene nodes or per-frame texture loading.

Each region has its own dark material/light palette and uses its own existing
rear-view artwork. Open routes show sky and the separate cloud/parallax plate
over low retaining walls; enclosed routes use conduit/enclosed materials;
maintenance uses the maint/alternate-route set, closer frames and warm lamps.
Missing artwork retains solid geometry. Reduced motion disables camera
parallax and vista breathing and slows forward scenery movement to 28%.

Added `tests/rearview/test_rail_scenery.gd` and UID:

- `test_every_region_resolves_its_own_route_materials`
- `test_setup_caches_art_without_reconfiguring_the_supplied_skin`
- `test_wall_bays_cover_depth_continuously_through_wrap_and_near_clipping`
- `test_portal_openings_preserve_the_player_lane_in_every_region`

Read-only source-art inventory confirms the requested route keys have files
for all five sets. The parent reports 26 rearview tests passed and one failing
scenery test: seven near-boundary assertions compared float32 Vector2 values
(`0.89999997615814`) against the double `0.9`. Updated both depth-bound
assertions to allow the existing `0.00001` continuity tolerance. Also clear
`_view` at the end of `draw`, so scenery retains no presenter reference between
draw calls. Parent rerun and visual quality/performance verification remain
pending. This worker performed no Godot import, engine run or commit.

## Integration / remaining work

Parent should create one instance, call `setup(flight.theme.art, art)` when
loading the campaign art, then call `draw` inside the already-established
transition transform before actors/weapons. This class owns the backdrop as
well as the walls. Replace the campaign ring pass and legacy
`ReefPassage.draw` with it; the latter resets the caller's draw transform.
`RailScenery` itself never changes that transform.

Parent checks: import, `tools/run_tests.sh -gselect=test_rail_scenery.gd`, the
rearview suite, and Compatibility captures of all five regions and the three
route types. Check moving portals, open-sky separation, gunfire contrast,
reduced motion, transition alignment and actual software-GL frame cost.
Separate-model review is still required by AGENTS.md.

## Failures / blockers

The dedicated grep tool failed while unpacking ripgrep, so read-only searches
used the installed shell tools. The parent's float32 boundary-test failure is
addressed above; its rerun remains centralized. No edits were needed to
`reef_passage.gd`.
