# Asset contract: sprites for Capsule Drive

This is the contract between the game and the art workers who render style
auditions in Blender. If a folder follows it, dropping the folder in makes it a
selectable style: no code or data changes, and no import step needed while the
game is running.

`tests/skins/test_asset_contract.gd` fails if the game ever asks for a sprite key
that isn't listed here.

## Where files go

- **Auditions:** `assets/auditions/<style>/`, one folder per style, on the art
  workers' own branch. The game code never writes there, and code workers never
  touch it.
- **Adopted styles:** `assets/skins/<style>/`.
- Every folder under either root becomes a style automatically. The folder name is
  the style id (`--skin=<style>`), and its capitalised name is the display name.
- An optional `skin.tres` (a `SkinDef` resource) in the folder overrides
  `display_name`, `pixel_scale` (default `0.5`) and `anim_fps` (default `12`).
- Anything missing falls back to the built-in placeholder shape for that key, so a
  partial style is still playable. Start with the ship and the bullets.

Switch styles in game with **F3 / F4**, or on the command line with
`--skin=<style>` (`film.bat -Skin <style>` on Windows).

## Global rules

| Rule | Value |
|---|---|
| Format | PNG, 8-bit RGBA, straight (non-premultiplied) alpha, transparent background |
| Camera | Orthographic, pure side view (camera on the -Y axis looking +Y in Blender, Z up). No perspective and no tilt. |
| Facing | Everything faces **right** (+X), including enemies. The game mirrors enemies at runtime. |
| Scale | Render at **2x** the logical size listed below. The game draws at `pixel_scale = 0.5` in a 1280x720 logical view, so 2x stays crisp at 1440p and 4K. |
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

| Key | Logical size | PNG | Speed | Notes |
|---|---|---|---|---|
| `bg_layer_0` | 1280x720 | 2560x1440 | slowest | Deep space or sky. Opaque. |
| `bg_layer_1` | 1280x720 | 2560x1440 | slow | Nebula or far structures. Mostly transparent. |
| `bg_layer_2` | 1280x720 | 2560x1440 | medium | Mid-ground skyline or terrain silhouettes in the bottom third. Transparent above. |
| `bg_layer_3` | 1280x720 | 2560x1440 | fast | **Foreground**, drawn in front of ships. Thin girders or pipes at the top and bottom edges only. Keep the middle 70% of the height empty. |

- Every layer must **tile seamlessly left to right**: the right edge continues into
  the left edge.
- The game stretches each layer to 1280x816 logical (48 px of overscan above and
  below for screen shake), so keep important detail out of the top and bottom 3%.
- Keep backgrounds darker and less saturated than anything you can collide with.
  The research notes (docs/SHMUP_RESEARCH.md, readability) explain why.

## Checklist for a style folder

1. `player_ship.png`, `option*.png`, the four `enemy_*` keys, both `boss_*` keys,
   `capsule*.png`, the seven `bullet_*` keys and `bg_layer_0..3.png`. That's 19 keys.
2. Every file is 2x the logical size, faces right, has a transparent background
   (except `bg_layer_0`), and strips have equal frame widths.
3. Run `film.bat -Autoplay -Seed 7 -Skin <style>` (or
   `godot --path . -- --autoplay --seed=7 --skin=<style>`) and press F3/F4 to
   compare against other styles. Run it once with `-Compat` as well; that's the
   renderer a laptop without Vulkan or D3D12 uses.
