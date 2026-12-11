# Shmup Research: Gradius-style Roguelike in Godot 4.8

Research brief for pivoting the project into a horizontal, Gradius-style shoot 'em up where the player drafts rule-bending upgrades between stages. Compiled 2026-12-11 against Godot 4.8, which shipped on 2026-12-10 [72]. Bracketed numbers point to the numbered Sources list at the end. Statements marked *rule of thumb* are practitioner heuristics with no source behind them.

---

## 1. Horizontal shmup design best practice

### 1.1 The Gradius power meter
- Specific enemies (red ones, or the last ship of a formation) drop red capsules. Each capsule moves the highlight one slot right: Speed Up, Missile, Double, Laser, Option, then "?" (a shield that absorbs a set number of hits). Pressing the power button buys the highlighted item and resets the meter. Collecting a capsule while "?" is highlighted wraps the cursor back to Speed Up [1][2].
- Constraints that matter: Speed Up stacks up to 5 times, but too much speed causes "over control" [2]. Double and Laser exclude each other [1]. You can hold up to 4 Options [1]. After every 15 red capsules a blue capsule drops, and grabbing it clears weak enemies [2].
- The series already bends its own meter rules, which is direct precedent for our drafts:
  - Gradius III's Edit Mode lets you choose the weapon in each slot. It adds a seventh "!" slot with odd trades such as *Lives for Options*, plus *Reduce*, which shrinks your hitbox instead of shielding you [6].
  - Gradius Gaiden's *Gauge Edit* lets you reorder the meter itself [7].
  - Gradius V adds four Option behaviors (Freeze, Direction, Spacing, Rotate), controlled with a dedicated button [5].

### 1.2 Options (multiples)
- An Option copies the ship's weapons and follows its exact path [1]. The standard implementation keeps a ring buffer of past ship positions and places Option *i* at history index `(i+1)*N` [3].
- Only write to the history when the ship actually moves. Otherwise the Options collapse onto the ship whenever it stops [4].

### 1.3 Readable bullets and telegraphing
- **Contrast through value.** Bullets work best with a bright core next to a dark rim. A low-contrast, midtone background leaves the extreme values free for threats. Reds, pinks and purples clash less with explosions and gold items than yellow or orange do [8].
- **Draw order.** Enemy bullets render above everything else, including the player, items and explosions [8].
- **Shape shows direction.** Elongated or arrow-shaped bullets show where they are heading. Round bullets do not telegraph turning [9][10]. Grouping bullets into lines, stretching them, or adding trails makes trajectories readable. A lone stray bullet feels unfair [8].
- **Speed and spawn rate set density.** Together they decide how tightly bullets bunch up [9]. Faster bullets force the player to watch a wider area of the screen [11].
- **Three pattern types** [8]:
  - *Aimed* patterns target the player and push them to move.
  - *Static* patterns follow fixed paths and act as obstacles.
  - *Random* patterns keep things fresh but can create unfair situations.
- **Telegraphs.** Every boss attack needs a distinct tell, roughly 0.2–0.4 s before fast attacks and up to 1 s before complex ones [20].

### 1.4 Hitbox
- Bullet hell spread because only a small part of the ship counts as the hitbox, a convention Batsugun started [12]. Games often mark the hitbox with a bright cockpit or a dot [13].
- Example sizing: a 32 px sprite with a 2–4 px hitbox [14]. Keep the hitbox centered [8].
- Give enemies generous hurtboxes so near-misses still register [8].
- Movement should have no inertia, and diagonal speed should be normalized [8].

### 1.5 Rank (dynamic difficulty)
- Rank automatically adjusts difficulty to how well you are doing. It comes in two kinds: *static* rank only climbs, while *dynamic* rank moves both ways. Modern designs often make it visible to the player [13].
- Gradius III computes rank as DIP difficulty + loop/stage + power-ups (+1 per Option, +4 for the shield). Rank raises enemy speed, firing aggression, bullet speed and boss behavior [15].
- In Gradius IV, each death lowers rank, which makes recovering easier [15].

### 1.6 Checkpoints, death and accessibility
- In Gradius, dying sends you back to a checkpoint with no power-ups ("Gradius Syndrome") [16][13]. The checkpoints originally came from a memory limitation, not a design choice [17].
- An unspent capsule on the meter survives death as one free power-up [18][6]. Nemesis spawns a recovery formation after you respawn [1].
- Salamander and Gradius V respawn you on the spot, and your Options stay behind so you can collect them again [19].
- Modern guidance: on death, clear the bullets, then give a few seconds of invincibility so deaths don't chain [8].

### 1.7 Stage pacing and bosses
- Spawn enemies in lanes, and overlap the waves so they feel like one level rather than isolated encounters [8].
- Vary the intensity. Constant pressure wears players out [8].
- Use set pieces and mid-bosses as landmarks the player can learn the stage by [8].
- Bosses:
  - Run about three phases: introduce attacks, add density, then combine what the player has learned [20].
  - Use a segmented health bar that shows the phase breaks [20][21].
  - Clear bullets and pause briefly at each phase transition [20].
  - Switch attacks every 5–10 s to keep the player alert [22].

### 1.8 Scoring
- Build scoring around conflicting goals, starting with score versus survival. *Linear* systems award fixed points per kill. *Exponential* systems use multipliers or chains and punish mistakes harder [8].
- Common mechanics: chains, bullet cancels and extends [13].
- Graze awards points for near-misses inside a ring around the hitbox. Each bullet should count once, with visible feedback [24].
- Jamestown's Vaunt is a meter fed by gold drops. Spending it gives a shield and a score multiplier, which you keep alive by continuing to collect gold [23].

### 1.9 Roguelike precedent
- **Steredenn:** each level is handcrafted waves plus a boss. After each boss you choose from five random power-ups. It has permadeath and a Daily Run [25][26].
- **Touhou 18 (Unconnected Marketeers):** a shop after each stage sells *Ability Cards* that change rules or add Options [27].
- **Nova Drift:** a build-crafting shmup with "super mods" that transform how weapons behave [28].
- **Vampire Survivors–likes ("bullet heaven"):** an auto-attacking roguelite shmup subgenre [29].
- **Balatro:** Jokers change scoring and can bend the rules themselves. Four Fingers, for example, lets four cards count as a Straight or Flush [30][31].

**Implications for our build**
- Model the power meter as a `PowerBarDef` Resource with ordered slots, wrap behavior and per-slot caps. Drafted cards then edit that data, Balatro-style, instead of hardcoding exceptions.
- Defaults: 6 slots, wrap enabled, Double/Laser mutually exclusive, maximum 4 Options, Speed capped at 5.
- Options read from a movement-gated position ring buffer, one sample per physics tick.
- Make rank visible: power level plus stage index gives a band that scales bullet speed and fire rate. Lower it on death.
- Death: respawn in place, cancel bullets, 120 ticks of invincibility, lose one power tier, and drop Options so they can be collected again. Offer the classic Gradius checkpoint rule as a draftable *curse*.
- Reserve magenta, red and violet for enemy bullets, and draw them on a top canvas layer.

---

## 2. Godot implementation best practice

### 2.1 Many bullets
- **Avoid one `Area2D` + `Sprite2D` per bullet.** One benchmark shows 10,000 node-based bullets taking about 11 ms per frame, against about 0.66 ms for pooled arrays drawn with MultiMesh [35].
- **MultiMesh.** Draws thousands of instances in one draw call. Allocate the maximum count once and adjust `visible_instance_count` as bullets come and go [33][34]. A GDScript MultiMesh test held 60 fps with about 41,000 sprites [36].
- **Servers.** Godot recommends using the rendering and physics servers directly when nodes become the bottleneck at tens of thousands of objects. Don't *query* the servers every frame [32].
- **Batching and custom drawing.** Godot 4.4 brought 2D batching to Forward+, explicitly mentioning bullet hells as a beneficiary [38]. `_draw()` caches its draw commands, so call `queue_redraw()` only when something changes [40].
- **Collision as math.** A uniform grid plus exact circle tests beats physics pairs for crowds [37].
- **Object pools.** Allocate up front and recycle, sizing the pool so it never overflows [39].

### 2.2 Fixed timestep and determinism
- Advance the simulation in fixed `dt` steps and interpolate the rendering between them. Only a fully fixed `dt` gives exact reproducibility [41].
- `_physics_process` runs at a fixed 60 Hz by default; `_process` follows the frame rate [42]. If the game needs more physics ticks per frame than `max_physics_steps_per_frame` allows, it slows down instead of spiraling [44].
- Physics interpolation requires that all transforms change inside physics ticks [43].
- Use `RandomNumberGenerator` instances with a fixed seed for reproducible sequences. You can save and restore their `state` [45][46].

### 2.3 Scrolling, collision layers, input
- `Parallax2D` supersedes `ParallaxBackground`. `scroll_scale` below 1 makes a layer look farther away; above 1 makes it look nearer. `repeat_size` loops the texture [47]. `autoscroll` is measured in px/s, and `ignore_camera_scroll` detaches a layer from the camera [48].
- Collision objects have 32 layers. `collision_layer` says which layers an object sits on; `collision_mask` says which layers it scans [49].
- `Input.action_press()` simulates an action press that `is_action_just_pressed()` will see, which is ideal for a bot [50]. Input buffering commonly starts at about 6 frames [51].
- Godot 4.8 adds non-allocating `PhysicsDirectSpaceState2D` queries and Frame Time panels in the 2D editor [72].

### 2.4 Data-driven patterns
- Custom `Resource` classes serialize to `.tres` text files that work well with version control, and the Inspector can edit them [52].
- BulletML, by Kenta Cho, describes barrages as XML. Its verbs are `fire`, `wait`, `repeat`, `changeSpeed`/`changeDirection`/`accel` and `vanish`; directions can be `aim`, `absolute`, `relative` or `sequence`; time is measured in 1/60 s frames [53][54]. Cho himself concedes BulletML "is too complicated for most games" [55].

### 2.5 Lights, shaders, glow
- 2D lighting nodes: `CanvasModulate` for ambient color, `PointLight2D`, `DirectionalLight2D`, and `LightOccluder2D` for shadows. Light `height` matters for normal maps. Directional shadows are always infinitely long [56].
- `CanvasTexture` attaches normal and specular maps, expecting X+/Y+/Z+ normals [57].
- A MultiMesh counts as one object for light limits, so put lights on the glow pass rather than on individual bullets [34].
- `canvas_item` shaders support `blend_add` and modify `COLOR` [58].
- **HDR 2D glow (Forward+ or Mobile):**
  - Enable *Rendering > Viewport > HDR 2D*, add a `WorldEnvironment` with Background = Canvas and Glow on, and give objects a modulate above 1.0 to make them glow [59].
  - HUD elements go on a `CanvasLayer` above *Canvas Max Layer* so they don't glow [59].
  - HDR 2D renders in linear color, so samplers need `source_color` and alpha blending looks different [59].
  - The official demo sets `viewport/hdr_2d=true` [60].

**Implications for our build**
- `BulletWorld` node: struct-of-arrays in `PackedVector2Array`/`PackedFloat32Array`, a fixed-capacity pool, one `MultiMeshInstance2D` per bullet sprite type, and squared-distance circle checks against the player hitbox and graze ring each tick. Bullets never become nodes or physics bodies.
- Use physics layers only for the few things that need them: terrain, player, enemies and pickups. Name them in Project Settings.
- One `GameClock` tick counter drives all gameplay in `_physics_process`, at 60 Hz with interpolation on. Each run has a `RunRng` seed with separate sub-streams for drafts, spawns and patterns. Record the seed and per-tick input log for replays and bot runs.
- `EmitterDef` and `PatternDef` are Resources built from BulletML-style steps, one `.tres` per pattern, so parallel workers don't conflict.
- Buffer the Power and Bomb buttons for 6 ticks. Accept a bomb pressed within a few ticks after a hit (a "deathbomb" grace window) [8].

---

## 3. Making it look rich

### 3.1 Depth
- Use 4–6 `Parallax2D` layers, each with its own `autoscroll` speed, plus a fast foreground layer with `scroll_scale` above 1 [47][48].
- Keep the background midtone and desaturated so bullets stay readable [8].

### 3.2 Pre-rendered, normal-mapped sprites
- Dead Cells renders low-poly 3D models at small sizes with no antialiasing. Each frame is exported as a PNG plus a normal map and lit in-engine with a toon shader. The approach makes revisions and asset reuse cheap [61].
- In Blender: use an orthographic camera, enable the Normal pass, route it to a File Output node in the compositor, and disable color management for normals [62][63]. Godot expects X+/Y+/Z+ normals [57].

### 3.3 Particles, bloom, flash
- Prefer `GPUParticles2D`. `CPUParticles2D` receives no new features and is the fallback for low-end hardware [64]. GPU particles support `use_fixed_seed` and can collide with `LightOccluder2D` [73].
- Bloom is the HDR glow setup from section 2.5. Make bullets and explosions over-bright [59].
- Hit flash: in a `canvas_item` shader, mix `COLOR.rgb` toward white for a few frames [58][71].

### 3.4 Screen shake and hit-stop
- **Trauma-based shake (Eiserloh, GDC 2016)** [65][66]:
  - Keep trauma in the 0–1 range: hits add 0.2–0.5, and it decays linearly.
  - Shake strength is trauma² or trauma³.
  - In 2D, combine translation and rotation.
  - Use Perlin noise rather than random values; noise also survives pause, slow-motion and replays.
- **"The Art of Screenshake" (Nijman)** [67][68]: bigger, faster bullets; muzzle flashes; impact effects; kick in the opposite direction of fire; hit-stop.
- **"Juice it or lose it"** [69]: tweening and easing, squash and stretch, particles.
- **Hit-stop:**
  - Sakurai scales hit-stop with damage, gives projectiles less of it, and caps the maximum [70].
  - Practitioner numbers: about 4 frames for a solid hit, about 1 frame for ranged hits [71].

**Implications for our build**
- The `Juice` autoload owns trauma, hit-stop ticks, and a reduced-motion flag.
- Shake is a render-only `Camera2D` offset and never touches the simulation.
- Hit-stop is a deterministic count of skipped simulation ticks. Use it only for boss phase breaks, the boss kill, and player death, at most 6 ticks. Regular bullet hits get flash and particles only [70].
- Explosions get one short-lived `PointLight2D` from a small pool (max 8).
- *Rule of thumb:* for OBS clips, render at a fixed 1920×1080. Keep the action in the center 1080×1080 area so a vertical crop still reads, keep the HUD at the edges, and stay at least 2 px away from pure black or white for compression.

---

## 4. Decisions we take from this

| Area | Research basis | Decision for our slice |
|---|---|---|
| Simulation clock | [41][42][43][44] | All gameplay in one fixed 60 Hz `_physics_process` tick; integer tick counter is the clock; physics interpolation on; nothing gameplay-relevant in `_process`. |
| RNG / replays / bot | [45][46][50] | One seeded `RandomNumberGenerator` per run with sub-streams (draft, spawns, patterns); log seed + per-tick inputs; autoplay bot injects actions via `Input.action_press`. |
| Bullets | [32][33][35][37][39] | Bullets: pooled plain data (packed arrays) + one MultiMesh draw per bullet type per frame, collision via squared-distance circle checks in the fixed-step sim; no node or Area2D per bullet. |
| Player hitbox | [8][12][13][14] | Player hitbox radius ~3 px on a ~48 px sprite, centered on a bright cockpit, shown as a dot while focused/slow; graze ring ~20 px, once per bullet. |
| Bullet readability | [8][9][10][11] | Enemy bullets on top layer, bright core + dark rim, magenta/red/violet only; elongated sprites for fast/directional shots; midtone desaturated backgrounds. |
| Power bar | [1][2][6][7] | Power bar: 6 slots (Speed, Missile, Double, Laser, Option, Shield), capsules advance cursor with wrap, activate with a button; Double/Laser exclusive; defined as a Resource so drafts can reorder/resize/rewire it. |
| Options | [1][3][4][5] | Up to 4 Options reading a movement-gated position history at fixed tick spacing; they mirror the ship's current weapon. |
| Rank | [13][15] | Visible rank meter from power level + stage, scaling bullet speed/fire rate within capped bands; drops on death. |
| Death / respawn | [8][16][18][19] | Instant in-place respawn, bullet cancel, 2 s invulnerability, lose one power tier, dropped Options re-collectable; classic checkpoint-strip offered only as a drafted curse. |
| Stage & boss | [8][20][21][22] | ~90 s stage: intro → build → set piece → mid-boss → rest beat → 3-phase boss with segmented bar, bullet-cancel transitions, unique 0.3–1 s tell per attack. |
| Roguelike draft | [6][7][25][27][30][31] | After each stage, pick 1 of 3 rule-bending cards that mutate power-bar/Option rules (e.g. capsules advance 2, 5-slot bar, Options orbit), Balatro-Joker style. |
| Pattern data | [52][53][54][55] | `EmitterDef`/`PatternDef` Resources with BulletML-like steps (fire/wait/repeat; aim/absolute/sequence); one `.tres` per pattern for parallel authoring. |
| Scrolling | [47][48] | 4–6 `Parallax2D` layers using `autoscroll` + `repeat_size`, `ignore_camera_scroll` on; one foreground layer with scale > 1. |
| Look | [56][57][59][60][61][62] | Forward+, HDR 2D on, WorldEnvironment glow (Canvas background); over-bright modulate on bullets/FX; HUD above glow layer; Blender-rendered sprites + normal pass in `CanvasTexture`; pooled `PointLight2D` on explosions. |
| Juice | [58][65][67][70][71] | Trauma² noise shake (render-only), 2–4 frame hit-flash shader, hit-stop ≤ 6 ticks only on big events; reduced-motion toggle. |

---

## 5. Sources

1. Shmups Wiki — Gradius: http://www.shmups.wiki/library/Gradius
2. StrategyWiki — Gradius/Gameplay: https://strategywiki.org/wiki/Gradius/Gameplay
3. Raspberry Pi / Wireframe — Recreate the sprite-following Options from Gradius: https://www.raspberrypi.com/news/recreate-the-sprite-following-options-from-gradius-using-python-wireframe-issue-16/
4. Phaser — Options and Drones tutorial: https://www.phaser.io/tutorials/game-mechanics/options-drones
5. Shmups Wiki — Gradius V: https://shmups.wiki/library/Gradius_V
6. Shmups Wiki — Gradius III: https://shmups.wiki/library/Gradius_III:_Densetsu_kara_Shinwa_e
7. GameFAQs — Gradius Gaiden guide (Gauge Edit): https://gamefaqs.gamespot.com/ps/197466-gradius-gaiden/faqs/24943
8. Boghog's bullet hell shmup 101 (Shmups Wiki): https://shmups.wiki/library/Boghog's_bullet_hell_shmup_101
9. Sparen's Danmaku Design Studio — Guide A1: https://sparen.github.io/ph3tutorials/ddsga1.html
10. Sparen's Danmaku Design Studio — Guide A2: https://sparen.github.io/ph3tutorials/ddsga2.html
11. Sparen's Danmaku Design Studio — Guide A4: https://sparen.github.io/ph3tutorials/ddsga4.html
12. Wikipedia — Bullet hell: https://en.wikipedia.org/wiki/Bullet_hell
13. Shmups Wiki — Glossary: https://shmups.wiki/library/Help:Glossary
14. Flukz — Hitbox Design in Shmups: https://flukz.org/devlog/hitbox-design-shmup/
15. Shmups forum — Gradius III (AC) Rank System: https://shmups.system11.org/viewtopic.php?t=42968
16. Shmups forum — Gradius Beginner's 1-ALL Guide: https://shmups.system11.org/viewtopic.php?t=60147
17. Shmups forum — Gradius Developer Interviews: https://shmups.system11.org/viewtopic.php?t=42299
18. Giant Bomb — "Gradius Syndrome" review: https://giantbomb.com/user-reviews/uid/10262/gradius-syndrome
19. Gradius Wiki (Seesaa, JP) — respawn systems: https://seesaawiki.jp/w/kei_kof/d/%C9%FC%B3%E8%CA%FD%BC%B0
20. Flukz — Boss Fight Design for Indie Shmups: https://flukz.org/devlog/boss-fight-design-indie-shmup/
21. Game Developer — Video Game Boss Design For Shmups: https://www.gamedeveloper.com/design/video-game-boss-design-for-shmups
22. Shmups forum — Giest118's Guide to Making Good Bullet Hell Bosses: https://shmups.system11.org/viewtopic.php?t=44816
23. Shmups Wiki — Jamestown: https://shmups.wiki/library/Jamestown
24. Flukz — The Graze System in Shmups: https://flukz.org/devlog/graze-system-shmup/
25. Xbox Wire — Steredenn available now: https://news.xbox.com/en-us/2016/04/08/steredenn-available-now-for-xbox-one/
26. Pixelnest — Steredenn presskit: https://pixelnest.io/presskit/steredenn/
27. Touhou Wiki — Unconnected Marketeers: https://en.touhouwiki.net/wiki/Unconnected_Marketeers
28. Steam — Nova Drift: https://store.steampowered.com/app/858210/Nova_Drift/
29. Wikipedia — Vampire Survivors–like: https://en.wikipedia.org/wiki/Vampire_Survivors%e2%80%93like
30. Wikipedia — Balatro: https://en.wikipedia.org/wiki/Balatro
31. Balatro Wiki — Four Fingers: https://balatrowiki.org/w/Four_Fingers
32. Godot docs (4.8) — Optimization using Servers: https://docs.godotengine.org/en/4.8/tutorials/performance/using_servers.html
33. Godot docs — Optimization using MultiMeshes: https://docs.godotengine.org/en/stable/tutorials/performance/using_multimesh.html
34. Godot docs — MultiMesh class: https://docs.godotengine.org/en/stable/classes/class_multimesh.html
35. BlastBullets2D (benchmarks vs node-per-bullet): https://github.com/nikoladevelops/godot-blast-bullets-2d/
36. CptnRoughnight — Godot4Performance MultiMesh test: https://github.com/CptnRoughnight/Godot4Performance
37. Naio Games — Godot 4 performance in pure GDScript: https://naiogames.com/guides/godot-2d-horde-performance
38. Godot blog — Dev snapshot 4.4 dev 3 (2D batching): https://godotengine.org/article/dev-snapshot-godot-4-4-dev-3/
39. Game Programming Patterns — Object Pool: https://www.gameprogrammingpatterns.com/object-pool.html
40. Godot docs — Custom drawing in 2D: https://docs.godotengine.org/en/stable/tutorials/2d/custom_drawing_in_2d.html
41. Glenn Fiedler — Fix Your Timestep!: https://gafferongames.com/post/fix_your_timestep/
42. Godot docs — Idle and Physics Processing: https://docs.godotengine.org/en/stable/tutorials/scripting/idle_and_physics_processing.html
43. Godot docs (4.8) — Using physics interpolation: https://docs.godotengine.org/en/4.8/tutorials/physics/interpolation/using_physics_interpolation.html
44. Godot docs — Engine class (physics ticks): https://docs.godotengine.org/en/stable/classes/class_engine.html
45. Godot docs — Random number generation: https://docs.godotengine.org/en/stable/tutorials/math/random%5Fnumber%5Fgeneration.html
46. Godot docs — RandomNumberGenerator: https://docs.godotengine.org/en/stable/classes/class%5Frandomnumbergenerator.html
47. Godot docs — 2D Parallax: https://docs.godotengine.org/en/stable/tutorials/2d/2d_parallax.html
48. Godot docs — Parallax2D: https://docs.godotengine.org/en/stable/classes/class_parallax2d.html
49. Godot docs — Physics introduction (layers & masks): https://docs.godotengine.org/en/stable/tutorials/physics/physics%5Fintroduction.html
50. Godot docs — Input class: https://docs.godotengine.org/en/stable/classes/class%5Finput.html
51. Game Developer — GameMaker Platformer Jumping Tips (buffering): https://www.gamedeveloper.com/design/gamemaker-platformer-jumping-tips
52. Godot docs — Resources: https://docs.godotengine.org/en/latest/tutorials/scripting/resources.html
53. Kenta Cho — BulletML: https://www.asahi-net.or.jp/~cs8k-cyu/bulletml/index_e.html
54. Kenta Cho — BulletML Reference: http://www.asahi-net.or.jp/~cs8k-cYu/bulletml/bulletml_ref_e.html
55. Game Developer — The Indie Shooter Roundtable (Mak, Cho, Omega): https://www.gamedeveloper.com/design/the-indie-shooter-roundtable-mak-cho-and-omega-fire-at-will
56. Godot docs — 2D lights and shadows: https://docs.godotengine.org/en/stable/tutorials/2d/2d_lights_and_shadows.html
57. Godot docs — CanvasTexture: https://docs.godotengine.org/en/stable/classes/class_canvastexture.html
58. Godot docs — CanvasItem shaders: https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/canvas_item_shader.html
59. Godot docs — Environment and post-processing (glow in 2D): https://docs.godotengine.org/en/stable/tutorials/3d/environment_and_post_processing.html
60. Godot demo projects — 2D glow project.godot: https://github.com/godotengine/godot-demo-projects/blob/master/2d/glow/project.godot
61. Game Developer — Using a 3D pipeline for 2D animation in Dead Cells: https://www.gamedeveloper.com/production/art-design-deep-dive-using-a-3d-pipeline-for-2d-animation-in-i-dead-cells-i-
62. Koder makes Games — Render sprites with normal maps in Blender: https://games.kodera.pl/dev/render-sprites-with-normal-maps-in-blender/
63. FoozleCC — Blender sprite render script (normal pass): https://github.com/FoozleCC/blender_scripts/blob/main/render_8_direction_sprites
64. Godot docs — 2D particle systems: https://docs.godotengine.org/en/stable/tutorials/2d/particle_systems_2d.html
65. Squirrel Eiserloh — Juicing Your Cameras With Math (GDC 2016 slides): http://www.mathforgameprogrammers.com/gdc2016/GDC2016_Eiserloh_Squirrel_JuicingYourCameras.pdf
66. Game Developer — Video: Sprucing up cameras with math: https://www.gamedeveloper.com/programming/video-sprucing-up-cameras-with-math
67. Jan Willem Nijman — The Art of Screenshake (INDIGO 2013): https://www.youtube.com/watch?v=AJdEqssNZ-U
68. Game Developer — Vlambeer co-founder shares advice on better action games: https://www.gamedeveloper.com/design/vlambeer-co-founder-shares-advice-on-building-better-action-games
69. Jonasson & Purho — Juice it or lose it: https://www.youtube.com/watch?v=Fy0aCDmgnxg
70. Source Gaming — Sakurai, "Thinking About Hitstop": https://sourcegaming.info/2015/11/11/thoughts-on-hitstop-sakurais-famitsu-column-vol-490-1/
71. Cobo Makes Games — How to make combat feel good (hitstop, flash): https://cobomakesgames.com/blog/how-to-make-combat-feel-good/
72. Godot Engine — Godot 4.8 release notes: https://godotengine.org/releases/4.8/
73. Godot docs — GPUParticles2D: https://docs.godotengine.org/en/stable/classes/class_gpuparticles2d.html
