# Asset contract: sprites for Capsule Drive

This is the contract between the game and the art workers who render art in
Blender. Art arrives in two ways:

- **Level art sets.** Each level is a `LevelDef` (`data/levels/<id>.tres`). It
  points at an **art set** (`data/art/<style>.tres`), and the art set lists the
  folders to read.
- **Style auditions.** These are folders you can switch to live.

Code never hard-codes a PNG path. Paths live only in those `.tres` files.

`tests/skins/test_asset_contract.gd` fails if the game ever asks for a sprite key
that isn't listed here.

## Where files go

- **Level 1 (neon synthwave): `assets/level1/`.**
  - The art workers own this folder. Use any sub-folders you like (`ships/`,
    `enemies/`, `bg/`...): the art set searches up to four levels deep, skipping
    folders whose names start with `.` or `_`.
  - Level 1's art set (`data/art/neon_synthwave.tres`) searches
    `res://assets/level1` first, then `res://assets/auditions/neon_synthwave`.
    Every file that lands in `assets/level1/` replaces the audition version, and
    anything still missing falls back to the audition, then to the built-in
    placeholder.
- **The protagonist.** The neon player ship is the hero in every level.
  `data/art/protagonist_neon.tres` answers `player_ship`, `option`,
  `bullet_player` and `bullet_missile` before the level's own art set, from the
  same two folders. A later level's art set may include a ship; it's ignored.
- **Later levels** (hard-surface pixel, low-poly flat, toon, biomech) each get an
  `assets/level<N>/` folder and their own art set. That needs a new
  `data/levels/level_<N>.tres` and no code (see BACKLOG LVL tickets).
- **Auditions:** `assets/auditions/<style>/`, one folder per style, on the art
  workers' own branch. Code workers never touch it.
  - Every folder under `assets/auditions/` or `assets/skins/` becomes a selectable
    style. The folder name is the id (`--skin=<style>`).
  - **F3 / F4** cycle styles. The first entry, "Level art", follows the current
    level.
  - An optional `skin.tres` (a `SkinDef`) in the folder overrides the defaults.

### Names: contract keys or your own

Name files after the keys below, or keep the shared audition names. The key map
`data/art/audition_keys.tres` (`ArtKeyMap`) translates those names:

| Audition name | Used for game key(s) |
|---|---|
| `player_ship` | `player_ship` |
| `enemy_drone` | `enemy_dart`, `enemy_spinner` |
| `enemy_gunship` | `enemy_weaver`, `enemy_turret` |
| `boss_core` | `boss_core_warden` |
| `bullet_player` | `bullet_player` |
| `bullet_enemy` | `bullet_enemy_round`, `_violet`, `_big`, `_curve` |
| `bg_layer_far` / `_mid` / `_near` | level 1 background layers (and `bg_layer_0..2`) |

The exact key always wins over an alias. So once the full level 1 set ships
`enemy_turret.png`, turrets stop borrowing the gunship.

### Size: fitted, not fixed

Level art sets use `fit_to_size`. Each sprite is scaled to fit its logical size
below, keeping its aspect ratio, then multiplied by the set's `fit_scale` and
optional per-key `key_scales`. Any resolution works, but **2x the logical size**
stays crisp at 1440p and 4K. Folders without a `skin.tres` are also fitted.

## Global rules

| Rule | Value |
|---|---|
| Format | PNG, 8-bit RGBA, straight (non-premultiplied) alpha, transparent background |
| Camera | Orthographic, pure side view (camera on the -Y axis looking +Y in Blender, Z up). No perspective and no tilt. |
| Facing | Everything faces **right** (+X), including enemies. The game mirrors enemies at runtime. |
| Scale | Render at **2x** the logical size listed below (recommended). Level art is fitted to the logical size; plain `skin.tres` styles draw at `pixel_scale = 0.5` in a 1280x720 logical view. |
| Pivot | The sprite's centre is its pivot and roughly its hitbox centre. Keep the silhouette centred, with 4–8 px of transparent margin. |
| Lighting | Key light from the upper left. No baked drop shadows on the background. Bake rim light and emissive bits into the colour. |
| Glow | Don't paint bloom halos into sprites. The engine adds HDR glow. Paint emissive parts (engines, cores, eyes) bright and saturated so they bloom. |
| Colour language | Player side: cyans, teals and whites. Enemies: reds, magentas and purples. Enemy bullets must read instantly against every background layer. |

## Animation strips and normal maps

- **Static sprite:** `<key>.png`.
- **Animated strip:** `<key>_strip<N>.png`, with N frames of equal width laid out
  left to right in one row. Example: `enemy_dart_strip4.png` at 352x56 is four
  88x56 frames. Plays at `anim_fps` and loops.
- **Normal map (optional):** the same name plus `_n` (`player_ship_n.png`,
  `enemy_dart_strip4_n.png`), same size, tangent space, OpenGL convention (green
  up). With a normal map, 2D lights (explosions, beams, engine glow) light the
  sprite.
- Bullets are static: use `<key>.png` only, not strips.

## Sprite keys

Sizes are **logical** pixels. The PNG is 2x this.

### Player

| Key | Logical size | PNG at 2x | Frames | Notes |
|---|---|---|---|---|
| `player_ship` | 64x32 | 128x64 | 1 or strip 2–4 (engine flicker) | Nose at the right edge. The engine sits at the left edge; the game adds a light there. |
| `option` | 22x22 | 44x44 | strip 4–8 recommended | Gradius "Multiple" orb, which trails the ship. Should look hot and round. |

### Enemies

| Key | Logical size | PNG at 2x | Frames | Notes |
|---|---|---|---|---|
| `enemy_dart` | 44x28 | 88x56 | 1 or strip 2–4 | Fast fodder that flies in formations. |
| `enemy_weaver` | 44x44 | 88x88 | 1 or strip 4 | Sine-wave flyer that fires aimed shots. |
| `enemy_turret` | 44x40 | 88x80 | 1 | Sits on the floor. Draw the base at the bottom edge with the barrel up and left. |
| `enemy_spinner` | 60x60 | 120x120 | strip 8 (rotation) | Parks and sprays spirals. A rotating rim reads best. |

### Boss

| Key | Logical size | PNG at 2x | Frames | Notes |
|---|---|---|---|---|
| `boss_core_warden` | 300x220 | 600x440 | 1 | Armoured hull. Leave a socket at the **front-centre (left of centre)**: logical offset (-74, 0) from the sprite centre, radius about 26. The core is drawn there separately. |
| `boss_core_warden_core` | 53x53 | 106x106 | strip 4–8 (pulse) | The glowing weak point (Gradius "core"). Make it the brightest thing on screen. |

### Pickups

| Key | Logical size | PNG at 2x | Frames | Notes |
|---|---|---|---|---|
| `capsule` | 22x22 | 44x44 | strip 2–4 (blink) | Red power capsule. Must read as a pickup, never as an enemy bullet. |

### Bullets

Drawn with one MultiMesh per bullet type, tinted by the bullet's colour and pushed
over-bright for glow. **Paint bullets white to light grey** with a brighter core, so
the tint and glow do the colouring.

| Key | Logical size | PNG at 2x | Notes |
|---|---|---|---|
| `bullet_player` | 30x9 | 60x18 | Tracer with a hot head on the right. |
| `bullet_missile` | 22x10 | 44x20 | Player missile body (a real sprite, not tinted). A smoke trail is added by VFX. |
| `bullet_enemy_round` | 18x18 | 36x36 | Round orb with a bright core and dark outline ring. |
| `bullet_enemy_violet` | 16x16 | 32x32 | Same family, smaller. |
| `bullet_enemy_needle` | 28x9 | 56x18 | Elongated, pointing right (rotated to its heading). |
| `bullet_enemy_big` | 34x34 | 68x68 | Slow, large orb. |
| `bullet_enemy_curve` | 14x14 | 28x28 | Small orb used in curving spirals. |

### Background layers (parallax)

A level lists its own layers, back to front, in `LevelDef.backgrounds`. Each
`BackgroundLayerDef` has an art key, a speed, a tint, and a `front` flag (drawn in
front of ships). Level 1 uses:

| Key | Speed (px/s) | Notes |
|---|---|---|
| `bg_layer_far` | 8 | Deep space or sky. The only layer allowed to be opaque. |
| `bg_layer_mid` | 24 | Far structures. Transparent where there's nothing. Dimmed by its tint. |
| `bg_layer_near` | 60 | Mid-ground terrain or skyline. Dimmed further. |
| `bg_layer_front` | 150, front | Optional foreground girders at the top and bottom edges only. Keep the middle 70% empty. |

- Any resolution with a 16:9 aspect works. 1920x1080 and 2560x1440 are both fine.
- If none of a level's layers have art, generated placeholder layers stand in. If
  some do, the missing layers are hidden: real art and placeholders never mix.
- Levels with no `backgrounds` list fall back to the stage's four default keys,
  `bg_layer_0`, `bg_layer_1`, `bg_layer_2` and `bg_layer_3`. Layer 3 is the
  foreground.

- Every layer must **tile seamlessly left to right**: the right edge continues into
  the left edge.
- The game stretches each layer to 1280x816 logical (48 px of overscan above and
  below for screen shake), so keep important detail out of the top and bottom 3%.
- Keep backgrounds darker and less saturated than anything you can collide with.
  The research notes (docs/SHMUP_RESEARCH.md, readability) explain why.

## Checklist for a level or style folder

1. Provide `player_ship.png`, `option*.png`, the four `enemy_*` keys, both
   `boss_*` keys, `capsule*.png`, the seven `bullet_*` keys, and the level's
   background layers.
   - That's 19 keys plus backgrounds. Audition names from the table above count.
   - The protagonist keys come from the neon set in every level.
2. Every file faces right and has a transparent background (except the far
   layer), and strips have equal frame widths.
3. Check it in game:
   - Level art: `film.bat -Autoplay -Seed 7 -Level level_1` (or
     `godot --path . -- --autoplay --seed=7 --level=level_1`).
   - A style folder: `-Skin <style>`, then press F3/F4 to compare.
   - Run once with `-Compat` as well. That's the renderer a laptop without Vulkan
     or D3D12 uses.
