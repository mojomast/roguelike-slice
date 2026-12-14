# VFX research: fast, high-wow effects for the Gradius-style shooter (Godot 4.8)

Prepared 2026-12-11 for `mojomast/roguelike-slice` (public). This is the original research brief; ARCHITECTURE.md §6 describes the VFX architecture that shipped.
Target: Godot 4.8, GDScript, 2D, **Forward+ primary**, **Compatibility fallback**. Every factual claim cites a source in the
Sources list at the bottom ([S1], [S2], ...). Where no data exists, this file says so. No benchmark numbers are invented; the
few numbers quoted are the source's own measurements.

---

## 0. TL;DR for AI coding workers

1. **Glow is the single biggest wow lever.** Turn on `rendering/viewport/hdr_2d`, add one `WorldEnvironment` with
   `background_mode = BG_CANVAS` and glow on, and make anything that should glow brighter than white
   (`modulate = Color(2,2,2)`). All three are required; missing any one gives zero glow [S5][S6]. HDR 2D works only on
   Forward+/Mobile; Compatibility glow is a reduced implementation and has no HDR 2D, so it must fall back to a lower
   threshold [S5].
2. **Never one node per bullet / spark / trail segment.** Draw bullets with one `MultiMesh` per bullet type through
   `RenderingServer`, collide them through `PhysicsServer2D` (shared areas/shapes), and pool everything [S9][S10][S11][S12].
3. **Beams, lasers, lightning, shields and explosions are procedural `canvas_item` shaders** on a quad or `Line2D`
   (SDF/noise driven, `blend_add`), with uniforms exposed, so one shader covers many looks via `.tres` materials [S16][S20–S27].
4. **Screen-space distortion (shockwaves, heat haze, rail-gun warp, chromatic aberration, CRT) is one post stack** of
   `hint_screen_texture` shaders on full-screen `ColorRect`s in `CanvasLayer`s, with `BackBufferCopy` between overlapping
   readers [S14][S15].
5. **GPUParticles2D by default, CPUParticles2D when you need Compatibility features.** Sub-emitters, particle trails and
   `emit_particle()` do nothing on Compatibility [S1][S2]; 2D attractors do not exist at all [S29][S30].
6. **Compute shaders (RenderingDevice) only on Forward+/Mobile** and not headless [S17][S18][S19] — they are the natural
   cloud-GPU feature (GPU bullet/particle sim drawn via `Texture2DRD` with no readback [S31]).
7. Everything is built from **small composable blocks** (emitter, trail, beam core, glow, flash, distortion, shake,
   hit-stop, light) that a `.tres` `VfxDef` combines — adding a new weapon look is a data change, not code.

---

## 1. Engine facts that shape every decision

| Fact | Consequence | Source |
|---|---|---|
| GPUParticles2D is the recommended node; CPUParticles2D gets no new features but can be faster on low-end/GPU-bound systems and supports physics interpolation | Default to GPU; CPU for Compatibility-critical or interpolated effects | [S3] |
| On Compatibility, GPUParticles2D **trails draw nothing at all (not even the particles)**, sub-emitter bursts never show, `emit_particle()` emits nothing; collision works only with `LightOccluder2D` | Never rely on sub-emitters/trails/emit_particle on the fallback path; spawn bursts from script and use velocity-aligned streak textures | [S1][S2] |
| `amount` change reallocates; change `amount_ratio` at runtime instead. Emission rate = `amount * amount_ratio / lifetime` | VFX quality scaler uses `amount_ratio` only | [S4] |
| GPUParticles2D collides with `LightOccluder2D` (SDF collision), not PhysicsBody2D; `collision_base_size` sets radius | Shell casings/debris bounce on terrain via occluders | [S4][S32] |
| No 2D particle attractors; workaround is custom particle process shader | Implement "black hole / tractor" pulls in a `shader_type particles` shader | [S29][S30] |
| Particle process shaders (`shader_type particles`) have `start()`/`process()`, USERDATA1–6, `emit_subparticle()` with flags | Custom motion (homing sparks, spiral plasma) without CPU | [S28] |
| 2D glow needs HDR 2D + WorldEnvironment glow + Background=Canvas; HUD on a `CanvasLayer` is excluded unless `canvas_max_layer` covers it | Keep HUD on its own layer; glow budget via `modulate` intensity | [S5][S6][S7] |
| HDR 2D renders 2D in linear space: colour samplers in `canvas_item` shaders must use `source_color`, low-alpha sprites look stronger | Every shader in the library declares textures with `source_color` | [S5] |
| Compatibility glow hides Levels, Normalized, Strength, Blend Mode, Mix, Map | Keep glow tuning to intensity/threshold/bloom for parity | [S5] |
| `hint_screen_texture` copies the screen once at the first reader; overlapping readers need a `BackBufferCopy` between them; `filter_*_mipmap` + `textureLod` gives cheap blur | One post stack, ordered; mipmapped screen texture for blur/heat haze | [S14][S15] |
| `CanvasGroup` renders children into a backbuffer and draws them as one item; keep `fit_margin`/`clear_margin` small; it is **not** a batching optimisation | Use for "whole ship dissolves/flashes as one" and metaballs, not for perf | [S13][S34] |
| Godot 4.4+ batches 2D in all renderers; batches break on texture/material/blend/filter changes | Atlas all VFX textures; share materials; group draws by blend mode | [S34][S35] |
| `RenderingServer`/`PhysicsServer2D` direct use skips the scene tree; never query servers per frame (stalls) | Bullets write-only to servers; keep a CPU mirror of state | [S10] |
| RenderingDevice/compute: Forward+/Mobile only, not headless, not Compatibility | GPU-sim features need a CPU fallback and must be skipped in headless CI | [S17][S18][S19] |
| Godot 4.8 added **Trail3D only** (no Trail2D); 4.8 also adds 2D editor View Information / Frame Time panels and non-allocating physics query methods | 2D trails stay Line2D / MultiMesh ribbons; use new 2D frame-time panel and non-allocating queries | [S8] |
| Canvas `texture_sdf()` reads an SDF built from LightOccluder2D nodes with SDF Collision on | Shaders can make beams "lick" walls / mask smoke by terrain | [S16][S32] |

---

## 2. Per-effect technique table

Cost key (qualitative, no benchmarks exist for these specific effects unless cited): **L** = one quad/line + cheap shader,
**M** = particles in the low hundreds or one screen-read, **H** = full-screen pass, many particles, or per-pixel loops.
"Compat" = Compatibility renderer note.

### 2a. Weapons

| Effect | Best technique | Nodes / shaders | Cost | Compat note |
|---|---|---|---|---|
| Continuous laser | Procedural beam core: quad (or 2-point `Line2D`, `texture_mode` stretch) with an SDF falloff shader (hot white core + coloured falloff), UV-scrolling noise for flicker, HDR modulate >1 for glow. Length set by a raycast each physics tick. Start/end caps are pooled one-shot emitters + flash sprite | `BeamCore` (Node2D + quad), `beam_core.gdshader`, `RayCast2D` or `PhysicsDirectSpaceState2D` query, `GlowSprite`, impact `Emitter` | L | Works; glow weaker (no HDR 2D) — raise core width/brightness via the Compat profile |
| Pulse laser (Gradius "laser") | Same shader on a short travelling segment; MultiMesh if many | `beam_core.gdshader` on MultiMesh instances; `INSTANCE_CUSTOM` carries age/length | L | Works |
| Wavy beam | Beam shader with vertex or UV sine displacement (`sin(uv.x*freq - TIME*speed)*amp`), or Line2D whose points follow a sine | `beam_core.gdshader` `wave_amp/wave_freq` uniforms | L | Works |
| Charge beam | Charge phase: inward spiral particles (custom particles shader since no 2D attractors) + growing glow orb + rising shake trauma; release: fat beam core + screen shockwave + hit-stop | `Emitter` (inward), `GlowSprite`, `BeamCore`, `ShockwaveEvent`, `ShakeEvent`, `HitStopEvent` | M | Inward particles: use CPUParticles2D or orbit math in a `canvas_item` vertex shader (no sub-emitters) |
| Homing missile + smoke trail | Missile = pooled sprite with steering; smoke = shared GPUParticles2D emitting in world space (`local_coords=false`) along the path, or a MultiMesh ring trail; exhaust = small additive glow | `Missile` pool, `Emitter` (smoke, world coords), `RibbonTrail` (MultiMesh), `GlowSprite` | M | GPU trails unsupported; world-space emitter or MultiMesh ribbon both work |
| Photon torpedo | Bright additive core orb + soft halo + lens-flare spikes in one procedural shader; small 2D light for lighting on normal-mapped terrain | `orb.gdshader` (radial SDF + star spikes), optional `PointLight2D` | L (+M if light) | Works; lights supported on Compat [S33] |
| Plasma ball | Animated noise inside a radial SDF mask (fbm scrolling), additive, slight wobble in vertex shader; trail of fading afterimages | `plasma.gdshader` (`#include noise.gdshaderinc`), `Afterimage` block | L | Works |
| Lightning / chain lightning | Generate jagged polyline on CPU (midpoint displacement, re-randomised every 2–3 frames), render with `Line2D` + additive glow texture, or a procedural bolt shader on a quad between two points; chain = target search then one bolt per hop | `LightningArc` block (Line2D pool), `lightning.gdshader` (CC0/MIT refs [S24][S26]), flash light | L–M | Works |
| Machine gun / chain gun | Bullets in MultiMesh; tracers = velocity-stretched quads (stretch by speed in vertex shader); muzzle flash = 2–3 frame flipbook sprite + 1-frame light flash; shell casings = GPUParticles2D with gravity and occluder collision | `BulletField` (MultiMesh + PhysicsServer2D), `tracer.gdshader`, `Flipbook`, `Emitter` (casings) | L per bullet | Casings: CPUParticles2D on Compat if you need per-shot `emit_particle` (unsupported on Compat [S2]); otherwise a looping emitter toggled `emitting` |
| Rail gun | Instant hitscan: draw full-length beam for 2–4 frames, then fade to a thin afterimage line with dissolve; screen-space distortion strip along the line; heavy shake + hit-stop | `BeamCore` (instant), `Afterimage`, `DistortionEvent` (line mode), `ShakeEvent`, `HitStopEvent` | M (screen read) | Screen texture works on Compat [S14]; no data found on perf difference |
| Options / multiples | Followers replay the ship's position history (ring buffer, delay N frames); visual = orb shader + ghost trail; reuse ship's `VfxDef` for their shots | `OptionTrail` gameplay node + `orb.gdshader` + `RibbonTrail` | L | Works |
| Force field / shield | Ellipse/circle SDF shader with fresnel-like rim, hex or noise pattern, hit ripples from a small uniform array of impact points+times; optional screen refraction | `shield.gdshader` (impacts as `uniform vec4 hits[8]`), optional screen-read variant | L (M with refraction) | Works |

### 2b. Environment and impact

| Effect | Best technique | Nodes / shaders | Cost | Compat note |
|---|---|---|---|---|
| Smoke | GPUParticles2D with soft noise texture, scale-up + alpha-fade curves, slow turbulence; blend mix (not add) so it occludes glow; flipbook smoke texture for richness | `Emitter` + `smoke_flipbook.tres` | M | Works |
| Steam | Same as smoke but whiter, faster rise, shorter life, additive edges; vents as looping emitters with `amount_ratio` LOD | `Emitter` | M | Works |
| Fire | Scrolling-noise fire shader on a quad (cheap, infinite) + ember particles; or flipbook | `fire.gdshader` (`noise.gdshaderinc`), `Emitter` (embers) | L–M | Works |
| Explosion (small) | Layered: 1-frame white flash, additive fireball flipbook or shader, sparks burst, smoke puff, 2D light pop | `Flash`, `Flipbook`/`fireball.gdshader`, `Emitter`×2, `LightPop` | M | Spawn bursts from script (no sub-emitters) [S2] |
| Explosion (boss) | Chain of small explosions over time + big shockwave ring (screen distortion) + chromatic pulse + debris + long shake + 2–3 hit-stops + zoom punch | composite `VfxDef` with `sequence` timings | H briefly | Works; keep shockwave count ≤ 2 concurrent on Compat (no data; conservative) |
| Shockwave | Full-screen or rect `hint_screen_texture` ring displacement, tween `progress` 0→1 (MIT ref [S21]) | `DistortionEvent` on post layer | M | Works |
| Sparks | GPUParticles2D, velocity-aligned (`particle_flag_align_y`), additive, short life, HDR modulate | `Emitter` (sparks) | L–M | Works |
| Debris | GPUParticles2D with gravity + `LightOccluder2D` collision (bounce) or a few pooled RigidBody2D for big chunks | `Emitter` (collision) | M | Collision needs LightOccluder2D or particles may not show [S2] |
| Hit flash | `hit_flash.gdshader` mixing sprite to white by a uniform, driven 0→1→0 over 2–4 frames; per-instance via instance uniforms | `FlashEvent` (sets `instance shader parameter`) | L | Works |
| Shield ripple | See shield; impact list uniform | `shield.gdshader` | L | Works |
| Heat haze | Screen-read shader with scrolling noise offset of `SCREEN_UV`, masked to exhaust area | `heat_haze.gdshader` on a rect + `BackBufferCopy` (rect mode) | M | Works |
| Screen-space distortion (general) | One distortion buffer approach: draw distortion "stamps" (normal-map-like offsets) into a SubViewport, then one full-screen pass reads screen + offset texture | `DistortionLayer` (SubViewport + post shader) | M–H | Works; SubViewport cost scales with resolution (no data found) |

### 2c. Composition / polish

| Effect | Best technique | Nodes / shaders | Cost | Compat note |
|---|---|---|---|---|
| Trails | **Line2D** (point history, `width_curve`, `gradient`) for a few hero trails; **MultiMesh ring of segments** for many (shader tapers/fades by age; source measured 13.7 → 5 ms and 316 → 28 draw calls in their 300-arrow test) [S11]; GPU particle trails only on Forward+/Mobile [S1]. No Trail2D exists; 4.8 added Trail3D only [S8] | `RibbonTrail` (MultiMesh), `LineTrail` (Line2D) | L–M | Line2D/MultiMesh fine; GPU trails break |
| Afterimages | Pool of N sprite copies snapshotting texture/frame/transform every k frames, fading; or `CanvasGroup` copies for multi-part ships (GDQuest ghost trail ref [S36]) | `Afterimage` block | L | Works |
| Chromatic aberration | Post shader sampling R/G/B at offset `SCREEN_UV`, strength pulsed by events | `post_chroma` pass in post stack | M (full-screen) | Works |
| CRT / scanlines | Final post pass: scanlines, mask, curvature, vignette (MIT refs [S22][S23]) — toggle in options | `post_crt` pass | M | Works |
| Bloom / glow tuning | WorldEnvironment glow: threshold 1.0 with HDR 2D, intensity per stage; emissive via `modulate` > 1 (source measured: brightness 2.0 glowed ~12 px, 3.0 ~19 px at defaults in 960×540) [S6] | one `WorldEnvironment` per stage | M | Compat: no HDR 2D, lower threshold to get glow; everything bright glows [S5][S6] |
| 2D lights and shadows | `PointLight2D` for explosions/muzzle (short-lived), `LightOccluder2D` on terrain; PCF13 only for a few lights [S33] | `LightPop` block (pooled lights) | M per light (scales with lit pixels [S33]) | Supported in Compat [S33] |
| Normal-mapped sprites | `CanvasTexture` with normal (+specular) maps; Blender auditions can bake normals | `CanvasTexture` per ship/enemy | L | Works [S33] |
| Palette cycling | 1D palette texture lookup by sprite index colour, offset by `TIME` — ideal for "power-up glow" and Gradius-style flashing capsules | `palette_cycle.gdshader` | L | Works |
| Flipbooks | Atlas sheet + `AnimatedSprite2D`, or particle `CanvasItemMaterial` particle animation (h/v frames) | `Flipbook` block | L | Works |
| Time-stop / hit-stop | `Engine.time_scale = 0.05` (not 0) with a real-time timer (`create_timer(d, true, false, true)`), owned by an autoload with a token so overlapping stops don't cut each other [S37][S38] | `HitStopEvent` → `VfxBus` autoload | L | Works |
| Screen shake | Trauma 0–1 on Camera2D, displacement = trauma^2 × noise, decays in real time so it plays during hit-stop [S37][S39] | `ShakeEvent` → camera rig | L | Works |
| Zoom punch | Tween `Camera2D.zoom` 1.0 → 1.04 → 1.0 over ~100 ms on big hits (value is a design starting point, not sourced) | `ZoomPunchEvent` | L | Works |

---

## 3. Recommended VFX architecture (composable, data-driven)

### 3.1 Principles
- **Blocks, not effects.** Code only exists for ~12 small building blocks. Every weapon/impact look is a `.tres` that lists
  blocks + parameters. New look = new `.tres`, zero code.
- **One spawner.** All gameplay code calls `VFX.play(id, pos, params)` or `VFX.attach(id, node)`; nobody instantiates VFX
  scenes directly.
- **Everything pooled, prewarmed at stage load, zero allocations per frame.**
- **Signals, not references.** Gameplay emits `EventBus.hit(...)` / `weapon_fired(...)` (the repo already has
  `src/core/event_bus.gd`); a `WeaponVfxBinder` maps events to `VfxDef`s.
- **Renderer profiles.** One `VfxProfile` resource per renderer (Forward+ vs Compatibility) swaps blocks/params that break
  on Compat (GPU trails → MultiMesh ribbon; sub-emitter → scripted burst; HDR glow → threshold glow).
- **Shaders share one include library**, every tweakable is a `uniform` with a hint so `.tres` materials can vary it.

### 3.2 Folder layout (fits the existing `src/` + `data/` convention)

```
src/vfx/
  vfx_bus.gd                 # autoload "VFX": the single pooled spawner API
  vfx_pool.gd                # generic per-def pool (prewarm, acquire, release, LRU steal)
  vfx_instance.gd            # runtime container: owns blocks, lifetime, release
  vfx_profile.gd             # Resource: renderer profile + quality scaler
  defs/
    vfx_def.gd               # Resource: id, blocks[], sequence, pool_size, lifetime, tags
    vfx_block_def.gd         # Resource base: block type + params + delay
    weapon_vfx_def.gd        # Resource: muzzle/projectile/trail/impact/beam VfxDef refs
  blocks/                    # the only VFX code; each <= ~150 lines, one responsibility
    emitter_block.gd         # GPU/CPU particles (profile decides), burst or loop
    flipbook_block.gd
    glow_sprite_block.gd     # additive sprite, HDR modulate
    beam_core_block.gd       # quad/Line2D + beam_core shader, length from raycast
    lightning_arc_block.gd   # jagged polyline generator + Line2D pool
    ribbon_trail_block.gd    # MultiMesh ring trail
    line_trail_block.gd      # Line2D hero trail
    afterimage_block.gd
    light_pop_block.gd       # pooled PointLight2D with energy curve
    flash_event_block.gd     # instance-uniform hit flash on a target
    distortion_event_block.gd# stamps into DistortionLayer (ring/line/haze)
    shake_event_block.gd     # -> CameraRig.add_trauma
    hitstop_event_block.gd   # -> HitStop autoload
    zoom_punch_block.gd
    post_pulse_block.gd      # chroma / exposure pulse on post stack
  post/
    post_stack.tscn          # CanvasLayers: distortion -> chroma -> crt; BackBufferCopy where needed
    distortion_layer.gd      # SubViewport offset buffer
  camera/
    camera_rig.gd            # trauma shake + zoom punch (real-time decay)
  hitstop.gd                 # autoload "HitStop" (token-based, ignore_time_scale timer)
  bullets/
    bullet_field.gd          # MultiMesh + PhysicsServer2D bullets (CPU path)
    bullet_field_gpu.gd      # compute path (Forward+ only) — cloud-GPU feature
assets/vfx/
  shaders/
    lib/                     # shared include set (.gdshaderinc)
      vfx_common.gdshaderinc   # constants, remap, hdr helpers, premultiply
      sdf2d.gdshaderinc        # circle/box/segment/capsule SDFs, smooth falloff
      noise.gdshaderinc        # hash, value/simplex noise, fbm, domain warp
      blend.gdshaderinc        # additive/screen/soft-light helpers, glow core
      uv_fx.gdshaderinc        # scroll, polar, wave, flipbook frame calc
      distortion.gdshaderinc   # offset decode, chroma split
      palette.gdshaderinc      # palette lookup + cycling
    beam_core.gdshader  orb.gdshader  plasma.gdshader  lightning.gdshader
    shield.gdshader  fire.gdshader  fireball.gdshader  hit_flash.gdshader
    dissolve.gdshader  tracer.gdshader  palette_cycle.gdshader
    post_distortion.gdshader  post_chroma.gdshader  post_crt.gdshader  heat_haze.gdshader
    particles/ spiral_in.gdshader  homing_sparks.gdshader   # shader_type particles
  textures/ vfx_atlas.png (+ .tres AtlasTextures)  noise/*.tres (NoiseTexture2D)
  materials/ *.tres          # ShaderMaterials = shader + uniform values (the "looks")
data/vfx/
  defs/      *.tres          # VfxDef: muzzle_vulcan, impact_small, explosion_boss, ...
  weapons/   *.tres          # WeaponVfxDef per weapon
  profiles/  forward_plus.tres  compatibility.tres
tests/unit/test_vfx_*.gd     # GUT (repo already uses GUT)
tools/vfx_gallery.tscn       # visual-check scene: cycles every VfxDef, filmable
```

### 3.3 Data model (.tres resources)

```gdscript
# src/vfx/defs/vfx_block_def.gd
class_name VfxBlockDef extends Resource
@export var block: StringName            # "emitter", "beam_core", "shake", ...
@export var delay := 0.0                 # seconds after play()
@export var params: Dictionary = {}      # block-specific; validated by the block
@export var material: Material           # optional look (ShaderMaterial .tres)
@export var texture: Texture2D
@export var compat_override: VfxBlockDef # used when profile == compatibility

# src/vfx/defs/vfx_def.gd
class_name VfxDef extends Resource
@export var id: StringName
@export var blocks: Array[VfxBlockDef] = []
@export var lifetime := 1.0              # auto-release time (attach mode: until detach)
@export var pool_size := 16
@export var max_alive := 32              # hard cap; oldest is stolen
@export var priority := 0                # quality scaler drops low priority first
@export var tags: PackedStringArray      # "impact", "boss", "post"

# src/vfx/defs/weapon_vfx_def.gd
class_name WeaponVfxDef extends Resource
@export var muzzle: VfxDef
@export var projectile: VfxDef           # attached to each projectile/beam
@export var trail: VfxDef
@export var impact: VfxDef
@export var kill: VfxDef
@export var bullet_material: Material    # for BulletField MultiMesh
```

Example `data/vfx/defs/railgun_fire.tres` (conceptual):
```
blocks = [
  { block="beam_core", params={instant=true, width=14, hold=0.06, fade=0.25}, material=mat_beam_rail.tres },
  { block="afterimage", delay=0.06, params={count=1, fade=0.4} },
  { block="distortion_event", params={shape="line", strength=0.02, dur=0.2} },
  { block="light_pop", params={energy=3.0, radius=256, dur=0.12} },
  { block="shake_event", params={trauma=0.45} },
  { block="hitstop_event", params={dur=0.05, scale=0.05} },
  { block="post_pulse", params={chroma=0.006, dur=0.15} },
]
```

### 3.4 Pooled spawner API (`VFX` autoload)

```gdscript
# One-shot at a world position; returns a handle (int), never a node reference.
VFX.play(id: StringName, at: Vector2, opts := {}) -> int
#   opts: rotation, scale, color, direction, target_pos, intensity (0..1), seed
# Attached / looping (beams, trails, engine glow): follows a node until stopped.
VFX.attach(id: StringName, to: Node2D, opts := {}) -> int
VFX.set_param(handle: int, key: StringName, value) -> void   # e.g. beam length each tick
VFX.stop(handle: int, immediate := false) -> void            # lets particles finish unless immediate
# Camera/time events can also be fired directly:
VFX.shake(trauma: float); VFX.hitstop(dur: float, scale := 0.05); VFX.zoom_punch(amount: float)
# Stage lifecycle:
VFX.prewarm(defs: Array[VfxDef]); VFX.clear_all()
# Debug/test:
VFX.stats() -> Dictionary   # alive per id, pool sizes, steals, allocations since prewarm
```
Rules: handles are generation-tagged ints (stale handle = no-op); `play()` never allocates after `prewarm()`
(pre-instantiated `VfxInstance`s, preallocated arrays); exhausted pool steals the oldest instance of that def;
GPUParticles2D one-shots use `restart()` on a pooled emitter (works on both renderers, unlike `emit_particle()` [S2]).

### 3.5 Shared shader include set
- All look parameters are `uniform`s with hints (`hint_range`, `source_color`, `hint_enum`) so materials vary in `.tres`.
- Per-instance variation via `instance uniform` + `CanvasItem.set_instance_shader_parameter()` [S53] or `INSTANCE_CUSTOM` for MultiMesh,
  so one material serves a whole pool without material duplication (keeps batching).
- Include rules from the docs: only `.gdshaderinc` can be included, no semicolon after `#include`, no cycles, max depth 25,
  avoid duplicate function names; use `#ifndef` guards [S40][S41].
- Every colour sampler uses `source_color` because HDR 2D is linear [S5].
- `render_mode blend_add` for light-like effects (beams, sparks, orbs); `blend_mix` for smoke/debris; `unshaded` for
  anything that should ignore 2D lights [S16].

### 3.6 How to add a new effect (recipe)
1. **Reuse first.** Check `tools/vfx_gallery.tscn` for an existing block/material close to the look.
2. **Make the look:** duplicate the closest `assets/vfx/materials/*.tres`, change uniforms (colour, width, noise speed).
   Only write a new `.gdshader` if no shader fits; it must `#include` from `lib/` and expose uniforms.
3. **Compose:** create `data/vfx/defs/<name>.tres` (`VfxDef`) listing blocks + params + delays. Set `pool_size`,
   `max_alive`, `priority`, and a `compat_override` for any block in the "breaks on Compat" list (§6).
4. **Bind:** for weapons, point the weapon's `WeaponVfxDef` slot at it; for world events, add it to the stage's
   prewarm list. No gameplay code change.
5. **Check:** run `tests/unit/test_vfx_defs.gd` (validates every def loads, blocks exist, params valid, pool sizes set),
   then open `tools/vfx_gallery.tscn`, pick the def, film it with `film.bat` on both renderers
   (`--rendering-method gl_compatibility` for the fallback).
6. **Budget:** confirm the gallery's overlay stays inside §5 budgets while 10 copies play.

---

## 4. Bullets at scale (bullet hell layer)

- **CPU path (default, both renderers):** `BulletField` keeps `PackedVector2Array` positions/velocities and a
  `PackedInt32Array` of states (struct-of-arrays), draws with one MultiMesh per bullet type via
  `RenderingServer.canvas_item_add_multimesh`, and collides with shared `PhysicsServer2D` areas/shapes or simple
  circle-vs-hitbox math (shmup hitboxes are tiny). Pattern from Godot's servers guide and Bullet Shower demo [S10][S12],
  BulletUpHell (PhysicsServer2D shared area) [S42], Naio Games MultiMesh recipe (custom cull rect, interpolation off on
  reused slots, headless stores no MultiMesh data so test a CPU mirror) [S11].
- Reported scale (author claims, not independently verified): `tama` addon (C++ GDExtension, RenderingServer +
  PhysicsServer2D) shows 25k bullets [S44]; PerfBullets (C++, Forward+/Mobile only, Godot 4.1–4.2) [S43]. A Reddit
  commenter suggests SoA + SIMD could give "3x" — unverified opinion [S44].
- No benchmark exists for pure-GDScript MultiMesh bullet counts in Godot 4.8 that I could find; measure with the gallery.
- 4.8 adds non-allocating `PhysicsDirectSpaceState2D` query methods — use them for beams/rail raycasts to stay
  allocation-free [S8].

---

## 5. Performance budget plan

No authoritative per-effect costs exist for Godot 4.8 2D; these are **targets to measure against**, not benchmarks.

| Budget | Target (Forward+, 1080p, 60 fps) | Compatibility target | How measured |
|---|---|---|---|
| Frame time | ≤ 16.6 ms total, VFX+post ≤ 5 ms GPU | same frame, VFX+post ≤ 4 ms | Visual Profiler (GPU/CPU per render step; any renderer) [S45]; 4.8 2D Frame Time panel [S8] |
| 2D draw calls | ≤ 300 in a boss scene | ≤ 200 | `get_viewport().get_render_info(RENDER_INFO_TYPE_CANVAS, RENDER_INFO_DRAW_CALLS_IN_FRAME)` (UI letters count too) [S46] |
| Live particles | ≤ 20k GPU; ≤ 3k CPU | ≤ 3k CPU-equivalent | sum of `amount*amount_ratio` alive via `VFX.stats()` |
| Bullets | ≤ 2k on screen (design cap; Gradius is not bullet hell) | ≤ 1k | `BulletField.alive_count` |
| Full-screen passes | ≤ 3 (distortion, chroma, CRT) + glow | ≤ 2 + glow | count post layers active |
| Screen copies | ≤ 2 BackBufferCopy/frame | ≤ 1 | scene audit test |
| Active 2D lights | ≤ 8 short-lived, shadows only on ≤ 2 | ≤ 4, no PCF13 | `LightPop` pool size |
| Per-frame allocations | 0 after prewarm | 0 | `Performance.OBJECT_COUNT` / `OBJECT_NODE_COUNT` stable across 600 frames [S47] |

Quality scaler: when frame time > budget for 30 frames, lower `amount_ratio` on low-priority emitters, drop CRT/chroma,
shrink distortion SubViewport, then cap `max_alive`. Viewport size changes Visual Profiler results, so always profile at
the same size [S45].

---

## 6. What breaks or degrades on Compatibility

| Feature | Status on Compatibility | Fallback | Source |
|---|---|---|---|
| GPUParticles2D trails | Draws nothing (not even particles) | MultiMesh ribbon or Line2D trail block | [S1][S2] |
| Sub-emitters | Not supported | Scripted burst at end point | [S1][S2] |
| `emit_particle()` | Not supported | Pool of one-shot emitters + `restart()` | [S2] |
| GPU particle collision | Only with LightOccluder2D; without occluder particles may not show | Ensure occluders or disable collision | [S2] |
| HDR 2D | Forward+/Mobile only | Threshold glow, everything bright glows | [S5][S6] |
| Glow options (Levels, Strength, Blend Mode, Mix, Map...) | Hidden/unavailable | Intensity/threshold only | [S5] |
| Compute shaders / RenderingDevice / Texture2DRD | Not available (also not headless) | CPU BulletField | [S17][S18][S19][S31] |
| Shader portability | Same high-level language but different backend (GLSL 3.30/ESSL 3.00) and some built-ins differ | Test every shader on both | [S48] |
| 2D lights, normal maps, shadows | Supported | — | [S33] |
| Screen-reading shaders, BackBufferCopy, CanvasGroup | No limitation found in docs | — | [S13][S14] |

---

## 7. Open-source VFX libraries and assets (with licenses)

| Resource | What's useful | License | URL |
|---|---|---|---|
| GDQuest godot-visual-effects | 2D explosion, laser beam, ghost trail/afterimage, starfield, trail | Code MIT; art CC-BY-NC-SA 4.0 (non-commercial: don't ship their textures) | https://github.com/gdquest-demos/godot-visual-effects [S36] |
| GDQuest godot-shaders | 2D dissolve, water, outline etc.; partly still porting to Godot 4 | Code MIT; art CC-BY-NC-SA 4.0 | https://github.com/gdquest-demos/godot-shaders [S49] |
| haowg/GODOT-VFX-LIBRARY | 35+ particle effects, 17+ shaders (flash, dissolve, heat distortion, energy barrier, chromatic aberration, radial blur), VFX manager, shake/freeze frame; Godot 4.5+ | MIT | https://github.com/haowg/GODOT-VFX-LIBRARY [S50] |
| kai777123/godot-4-free-vfx | 13 code-only samples incl. branching lightning + laser that stops at first hit, explosion shockwave/heat ripple, fire, gun impacts; some samples may be 3D, check per folder; very new (0 stars) | MIT | https://github.com/kai777123/godot-4-free-vfx [S51] |
| Godot demo projects (2D glow, Bullet Shower, particles) | Reference implementations | MIT | https://github.com/godotengine/godot-demo-projects [S7][S12] |
| BulletUpHell | Bullet patterns, PhysicsServer2D pooling (GDScript) | MIT | https://github.com/Dark-Peace/BulletUpHell [S42] |
| tama | C++ bullet hell, server bullets, 25k demo | MIT | https://github.com/teo-benavides/tama [S44] |
| Godot-PerfBullets | C++ MultiMesh bullets (Godot 4.1/4.2, Forward+/Mobile) | MIT | https://github.com/Moonzel/Godot-PerfBullets [S43] |
| Godot Shaders: Laser Blaster Glow (4.5) | Line2D laser with glow/core width uniforms | CC0 | https://godotshaders.com/shader/laser-blaster-glow/ [S20] |
| Godot Shaders: Laser Beam | flicker/wave/core uniforms | CC0 | https://godotshaders.com/shader/laser-beam/ [S20b] |
| Godot Shaders: Laser Beam and Lightning (4.4) | beam + lightning | MIT | https://godotshaders.com/shader/laser-and-lightning-beam/ [S24] |
| Godot Shaders: Energy Beams | beam variants | CC0 | https://godotshaders.com/shader/energy-beams/ [S25] |
| Godot Shaders: 2D Shockwave/Ripple (4.3) | screen-space ring + chromatic edge, `progress` uniform | MIT | https://godotshaders.com/shader/2d-shockwave-ripple-distortion-screen-space-chromatic-edge/ [S21] |
| Godot Shaders: Distortion/Shockwave (4.1) | simpler shockwave | CC0 | https://godotshaders.com/shader/distortion/ [S21b] |
| Godot Shaders: CRT Screen (4.3) | scanlines, curvature, RGB mask, vignette | MIT | https://godotshaders.com/shader/crt-screen-scanlines-curvature-rgb-mask-vignette/ [S22] |
| Godot Shaders: CRT Visual Shader (4.4) | CRT + chroma + noise + roll | MIT | https://godotshaders.com/shader/crt-visual-shader-godot-4-0/ [S23] |
| Godot Shaders: Random 2D Lightning Strikes | procedural lightning | CC0 | https://godotshaders.com/shader/random-2d-lightning-strikes/ [S26] |
| Godot Shaders: 2D Lightning, Electric Arc, plasma | arcs/plasma | MIT | https://godotshaders.com/shader/2d-lightning-electric-arc-plasma/ [S26b] |
| Godot Shaders: 2D Dissolve with Burn Edge (4.3) | no-texture dissolve | MIT | https://godotshaders.com/shader/2d-dissolve-with-burn-edge-no-texture-needed/ [S27] |
| Godot Shaders: Simple 2D dissolve | dissolve | CC0 | https://godotshaders.com/shader/simple-2d-dissolve/ [S27b] |

Godot Shaders license rules: code is CC0, MIT or GPLv3 per post; "Shadertoy port" posts keep the original licence
(default CC BY-NC-SA 3.0); screenshots/videos aren't covered [S52]. **Avoid GPLv3 and Shadertoy-port posts** for this
repo unless Kyle decides otherwise. MIT requires keeping the notice → add `assets/vfx/THIRD_PARTY.md`.

---

## 8. Cloud-GPU feature candidates (Devin T4 session)

All need Forward+/Mobile (RenderingDevice), have to be skipped in headless CI, and need a CPU fallback [S17][S18][S19].

1. **GPU bullet/particle field ("Neon Overdrive")** — compute shader advances 50k+ bullet/particle positions in a storage
   buffer, writes to a texture/buffer drawn via `Texture2DRD` (no CPU readback) [S31]; gameplay collision only for the few
   near the player (small readback of a region, or keep gameplay bullets on CPU and make the GPU field cosmetic:
   "bullet rain", debris storms, ember fields). Fits the existing `src/gpu_fx/` placeholder.
2. **GPU fluid smoke/fire field** — 2D stable-fluids grid in compute, advected by explosions and ship exhaust, displayed
   as a full-screen additive layer. Purely cosmetic → no gameplay readback.
3. **Distortion/"warp" field simulation** — compute-driven ripple height field (wave equation) that every shockwave and
   beam writes into; post pass reads it for refraction.
4. **Offline/T4-assisted asset baking** (not runtime): flipbook explosion/smoke sheets and normal maps rendered from Blender
   on the GPU — overlaps with the Blender style-audition bees.

Recommendation: candidate 1 (cosmetic GPU field with CPU fallback) is the cleanest demonstrable "clearly needs a GPU"
feature; 2 is the most visually striking but higher risk.

---

## 9. Backlog-ready tickets (disjoint files, each with a named check)

Model tags follow the repo's split (Opus = specs/cross-system, Gemini Neon = architecture + GPU, SWE-2.1 = single-system,
DeepSeek = routine). File sets are disjoint across tickets; VFX-01 must land first (others depend on its API only).

| ID | Family | Title | Files (owned) | Check | Tag |
|---|---|---|---|---|---|
| VFX-01 | Core | Pooled spawner + data model | `src/vfx/vfx_bus.gd`, `vfx_pool.gd`, `vfx_instance.gd`, `vfx_profile.gd`, `src/vfx/defs/*.gd`, `tests/unit/test_vfx_bus.gd` | GUT `test_vfx_bus`: prewarm then 1,000 `play()`s create 0 new objects (`Performance.OBJECT_COUNT` stable); stale handle no-op; steal-oldest on exhaustion | Opus spec → SWE-2.1 |
| VFX-02 | Shaders | Shared shader include library | `assets/vfx/shaders/lib/*.gdshaderinc`, `tests/unit/test_shader_lib.gd` | GUT compiles a probe shader including every inc (no duplicate symbols); visual: `tools/vfx_gallery` swatch page | SWE-2.1 |
| VFX-03 | Core | Glow + renderer profiles | `data/vfx/profiles/*.tres`, `src/vfx/glow_setup.gd`, `tests/unit/test_vfx_profile.gd` | GUT: profile selected from `RenderingServer.get_current_rendering_method()`; visual: HDR sprite at 2.0 glows on Forward+, threshold glow on Compat | DeepSeek |
| VFX-04 | Camera/time | Shake, hit-stop, zoom punch blocks | `src/vfx/camera/camera_rig.gd`, `src/vfx/hitstop.gd`, `src/vfx/blocks/shake_event_block.gd`, `hitstop_event_block.gd`, `zoom_punch_block.gd`, `tests/unit/test_hitstop.gd` | GUT: overlapping hit-stops restore `time_scale` to 1.0 only after the latest ends; trauma decays in real time during hit-stop | SWE-2.1 |
| VFX-05 | Particles | Emitter + flipbook + glow sprite + light pop blocks | `src/vfx/blocks/emitter_block.gd`, `flipbook_block.gd`, `glow_sprite_block.gd`, `light_pop_block.gd`, `tests/unit/test_emitter_block.gd` | GUT: emitter uses `restart()` not `emit_particle()`; Compat profile picks CPU path for flagged defs; visual: sparks/smoke/fire in gallery | SWE-2.1 |
| VFX-06 | Beams | Beam core block + beam/orb/plasma shaders | `src/vfx/blocks/beam_core_block.gd`, `assets/vfx/shaders/beam_core.gdshader`, `orb.gdshader`, `plasma.gdshader`, `assets/vfx/materials/beam_*.tres`, `tests/unit/test_beam_core.gd` | GUT: beam length stops at first collider (non-allocating query); visual: continuous, pulse, wavy, charge, rail looks in gallery | Gemini Neon |
| VFX-07 | Lightning | Lightning arc + chain targeting | `src/vfx/blocks/lightning_arc_block.gd`, `assets/vfx/shaders/lightning.gdshader`, `tests/unit/test_lightning_arc.gd` | GUT: seeded generator deterministic; chain hops ≤ N, no target twice; visual: chain across 5 enemies | SWE-2.1 |
| VFX-08 | Trails | Ribbon (MultiMesh) + Line2D trails + afterimage | `src/vfx/blocks/ribbon_trail_block.gd`, `line_trail_block.gd`, `afterimage_block.gd`, `assets/vfx/shaders/ribbon.gdshader`, `tests/unit/test_trails.gd` | GUT: ring buffer wraps without allocation, CPU mirror matches written segments (headless has no MultiMesh data [S11]); visual: 200 missiles with smoke trails | SWE-2.1 |
| VFX-09 | Bullets | BulletField (MultiMesh + PhysicsServer2D) + tracer shader | `src/vfx/bullets/bullet_field.gd`, `assets/vfx/shaders/tracer.gdshader`, `tests/unit/test_bullet_field.gd` | GUT: 2,000 bullets spawn/expire with 0 node creation; hit callback fires on overlap; visual: chain gun tracers | Gemini Neon |
| VFX-10 | Post | Post stack: distortion layer, shockwave, heat haze, chroma, CRT | `src/vfx/post/*`, `assets/vfx/shaders/post_*.gdshader`, `heat_haze.gdshader`, `src/vfx/blocks/distortion_event_block.gd`, `post_pulse_block.gd`, `tests/unit/test_post_stack.gd` | GUT: ≤ 2 BackBufferCopy nodes, layer order fixed; visual: shockwave over beam, CRT toggle | SWE-2.1 |
| VFX-11 | Impact | Hit flash, dissolve, shield ripple | `assets/vfx/shaders/hit_flash.gdshader`, `dissolve.gdshader`, `shield.gdshader`, `src/vfx/blocks/flash_event_block.gd`, `tests/unit/test_flash_event.gd` | GUT: flash uses instance uniform (no material duplication); visual: 8 simultaneous shield hits ripple independently | DeepSeek |
| VFX-12 | Content | Weapon + explosion VfxDef set (no code) | `data/vfx/defs/*.tres`, `data/vfx/weapons/*.tres`, `tests/unit/test_vfx_defs.gd` | GUT `test_vfx_defs`: every def loads, block names known, params validated, every Compat-breaking block has `compat_override` | DeepSeek |
| VFX-13 | Tools | VFX gallery + perf overlay | `tools/vfx_gallery.tscn`, `tools/vfx_gallery.gd`, `src/vfx/debug/vfx_overlay.gd` | Visual check: `film.bat` records gallery on both renderers; overlay shows draw calls, frame time, live particles vs §5 budgets | SWE-2.1 |
| VFX-14 | Binding | Weapon/event binder | `src/vfx/weapon_vfx_binder.gd`, `tests/unit/test_weapon_vfx_binder.gd` | GUT: `EventBus` fire/hit/kill signals produce the right `VFX.play` calls (spy); no direct VFX instancing in gameplay (grep test) | SWE-2.1 |
| VFX-15 | Cloud GPU | Compute bullet/particle field + CPU fallback | `src/vfx/bullets/bullet_field_gpu.gd`, `assets/vfx/shaders/compute/field.glsl`, `src/gpu_fx/*` (existing placeholder), `tests/unit/test_gpu_field_fallback.gd` | GUT (headless): falls back to CPU path cleanly; T4 session: film 50k-particle field + Visual Profiler capture | Gemini Neon |

---

## Sources
- [S1] Godot source, gpu_particles_2d.cpp warnings — https://github.com/godotengine/godot/blob/master/scene/2d/gpu_particles_2d.cpp
- [S2] Pixel Dreamer Studio, particles in Compatibility (tested 4.7) — https://www.pixeldreamerstudio.com/learn/particles-not-working-web-export/
- [S3] Godot docs, 2D particle systems — https://docs.godotengine.org/en/stable/tutorials/2d/particle_systems_2d.html
- [S4] Godot docs, GPUParticles2D (4.7) — https://docs.godotengine.org/en/4.7/classes/class_gpuparticles2d.html
- [S5] Godot docs, Environment and post-processing (glow in 2D) — https://docs.godotengine.org/en/stable/tutorials/3d/environment_and_post_processing.html
- [S6] Pixel Dreamer Studio, 2D glow measurements (4.7) — https://www.pixeldreamerstudio.com/learn/glow-does-nothing-in-a-2d-game-turn-on-hdr-2d-and-set-background-mode-to-canvas/
- [S7] Godot demo, 2D glow project.godot — https://github.com/godotengine/godot-demo-projects/blob/master/2d/glow/project.godot
- [S8] Godot 4.8 release notes — https://godotengine.org/releases/4.8/
- [S9] MultiMesh one-draw-call pattern: see [S11] and [S43]
- [S10] Godot docs, Optimization using Servers — https://docs.godotengine.org/en/stable/tutorials/performance/using_servers.html
- [S11] Naio Games, Godot 4 2D horde performance (MultiMesh trails benchmark) — https://naiogames.com/guides/godot-2d-horde-performance
- [S12] Godot demo, Bullet Shower — https://github.com/godotengine/godot-demo-projects/tree/master/2d/bullet_shower
- [S13] Godot docs, CanvasGroup — https://docs.godotengine.org/en/stable/classes/class_canvasgroup.html
- [S14] Godot docs, Screen-reading shaders — https://docs.godotengine.org/en/stable/tutorials/shaders/screen-reading_shaders.html
- [S15] Godot docs, BackBufferCopy — https://docs.godotengine.org/en/stable/classes/class_backbuffercopy.html ; Custom post-processing — https://docs.godotengine.org/en/stable/tutorials/shaders/custom_postprocessing.html
- [S16] Godot docs, CanvasItem shaders (render modes, SDF functions) — https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/canvas_item_shader.html
- [S17] Godot docs, RenderingDevice — https://docs.godotengine.org/en/stable/classes/class_renderingdevice.html
- [S18] Godot docs, Overview of renderers — https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html
- [S19] Godot docs, Using compute shaders — https://docs.godotengine.org/en/stable/tutorials/shaders/compute_shaders.html
- [S20] https://godotshaders.com/shader/laser-blaster-glow/ (CC0) ; [S20b] https://godotshaders.com/shader/laser-beam/ (CC0)
- [S21] https://godotshaders.com/shader/2d-shockwave-ripple-distortion-screen-space-chromatic-edge/ (MIT) ; [S21b] https://godotshaders.com/shader/distortion/ (CC0)
- [S22] https://godotshaders.com/shader/crt-screen-scanlines-curvature-rgb-mask-vignette/ (MIT)
- [S23] https://godotshaders.com/shader/crt-visual-shader-godot-4-0/ (MIT)
- [S24] https://godotshaders.com/shader/laser-and-lightning-beam/ (MIT)
- [S25] https://godotshaders.com/shader/energy-beams/ (CC0)
- [S26] https://godotshaders.com/shader/random-2d-lightning-strikes/ (CC0) ; [S26b] https://godotshaders.com/shader/2d-lightning-electric-arc-plasma/ (MIT)
- [S27] https://godotshaders.com/shader/2d-dissolve-with-burn-edge-no-texture-needed/ (MIT) ; [S27b] https://godotshaders.com/shader/simple-2d-dissolve/ (CC0)
- [S28] Godot docs, Particle shaders — https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/particle_shader.html
- [S29] Godot docs, 3D particle attractors ("not yet implemented for 2D") — https://docs.godotengine.org/en/stable/tutorials/3d/particles/attractors.html
- [S30] Godot issue #60909 — https://github.com/godotengine/godot/issues/60909 ; proposal #6624 — https://github.com/godotengine/godot-proposals/issues/6624
- [S31] Godot docs, Texture2DRD — https://docs.godotengine.org/en/latest/classes/class_texture2drd.html
- [S32] Godot docs, ParticleProcessMaterial — https://docs.godotengine.org/en/stable/classes/class_particleprocessmaterial.html
- [S33] Godot docs, 2D lights and shadows — https://docs.godotengine.org/en/stable/tutorials/2d/2d_lights_and_shadows.html ; CanvasTexture — https://docs.godotengine.org/en/stable/classes/class_canvastexture.html ; List of features — https://docs.godotengine.org/en/4.6/about/list_of_features.html
- [S34] Godot proposals discussion #12525 (2D batching in 4.4+) — https://github.com/godotengine/godot-proposals/discussions/12525
- [S35] Godot docs, GPU optimization — https://docs.godotengine.org/en/stable/tutorials/performance/gpu_optimization.html
- [S36] GDQuest godot-visual-effects — https://github.com/gdquest-demos/godot-visual-effects
- [S37] inkharbor, Hit-stop and screen shake (MIT code) — https://inkharbor.itch.io/hitfeel-kit/devlog/1701369/hit-stop-and-screen-shake-in-godot-4
- [S38] UhiyamaLab, Godot hitstop basics — https://uhiyama-lab.com/en/notes/godot/hit-feedback-hitstop/
- [S39] Game Feel Cookbook, trauma screen shake — https://sharik.fr/game-feel/blog/en/screen-shake-godot-4/
- [S40] Godot docs, Shader preprocessor — https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/shader_preprocessor.html
- [S41] Godot docs, ShaderInclude — https://docs.godotengine.org/en/stable/classes/class_shaderinclude.html
- [S42] BulletUpHell — https://github.com/Dark-Peace/BulletUpHell
- [S43] Godot-PerfBullets — https://github.com/Moonzel/Godot-PerfBullets
- [S44] tama addon post (r/godot) — https://www.reddit.com/r/godot/comments/1tyqwj3/spawning_25k_bullets_with_my_bullet_hell_addon/ ; repo https://github.com/teo-benavides/tama
- [S45] Godot docs, Debugger panel (Visual Profiler) — https://docs.godotengine.org/en/stable/tutorials/scripting/debug/debugger_panel.html
- [S46] Godot docs, Viewport render info — https://docs.godotengine.org/en/stable/classes/class_viewport.html ; issue #90133 — https://github.com/godotengine/godot/issues/90133
- [S47] Godot docs, Performance monitors — https://docs.godotengine.org/en/stable/classes/class_performance.html
- [S48] slicker.me, Godot 4 rendering backends comparison — https://slicker.me/godot/renderers.html
- [S49] GDQuest godot-shaders — https://github.com/gdquest-demos/godot-shaders
- [S50] haowg/GODOT-VFX-LIBRARY — https://github.com/haowg/GODOT-VFX-LIBRARY
- [S51] kai777123/godot-4-free-vfx — https://github.com/kai777123/godot-4-free-vfx
- [S52] Godot Shaders license — https://godotshaders.com/license/
- [S53] Godot docs, CanvasItem.set_instance_shader_parameter — https://docs.godotengine.org/en/stable/classes/class_canvasitem.html ; PR #99230 (2D instance uniforms) — https://github.com/godotengine/godot/pull/99230
