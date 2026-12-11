# Level 1 projectile assets

Procedural neon projectiles rendered headless in Blender. Player shots are cyan/white with violet accents; enemy shots are magenta/orange. Shapes use dim emissive fills, bright wire rims, small hot white cores and compositor glare.

- `bullet_vulcan`: compact cyan dart tracer; `laser_pulse`: travelling pulse with chevrons.
- `laser_beam_segment`, `wavy_beam_segment`, `railgun_beam_segment`, `lightning_segment`: horizontally tileable beams/arc.
- `charge_orb`: four growing charge frames; `plasma_ball`: four rotating swirl frames; `muzzle_flash`: three star-flash frames.
- `missile_homing`: dark shell, cyan fins and orange exhaust; `torpedo_photon`: orb with halo/lens spikes.
- `option_orb`: Gradius-style multiple; `shield_bubble`: translucent cyan ring with hex pattern.
- `enemy_bullet_small`, `enemy_bullet_large`, `enemy_needle`: hostile magenta/orange shots.

Tweak palette, emission strengths, glare and radii in the single `STYLE` block. Dimensions and frame counts come only from `level1_assets.py`; do not hard-code them elsewhere. Rendering all assets plus the contact sheet takes about 40 seconds on two CPU cores.
