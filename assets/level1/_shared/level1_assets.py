"""Level 1 asset table: the single source of file names, sizes and frame counts.

Each area is one folder, assets/level1/<area>/, built by one headless Blender
script, assets/level1/<area>/build.py, and checked by
tests/assets/test_level1_<area>.py. Adding an asset is one row here plus one
builder function in that area's build.py.

kinds:
  sprite      transparent background, transparent corners, side view facing right (+X)
  strip       `frames` equal cells laid left to right (cell = size[0] // frames); frames differ
  background  1920x1080 parallax layer, tiles horizontally; mostly transparent unless opaque_ok
  beam        horizontally tileable segment (left and right edge columns match)
  overlay     full-screen frame with a transparent centre
  font        glyph sheet; build.py also writes <name>_map.json (see FONT_MAP_KEYS)
  normal      tangent/object-space normal map, same size as its sprite
  sheet       contact sheet; size is a minimum
"""

AREAS = {
    "player": {
        "player_ship":           {"kind": "sprite", "size": (128, 64)},
        "player_ship_hero":      {"kind": "sprite", "size": (512, 256)},
        "player_ship_bank_up":   {"kind": "strip",  "size": (256, 64), "frames": 2},
        "player_ship_bank_down": {"kind": "strip",  "size": (256, 64), "frames": 2},
        "player_ship_thrust":    {"kind": "strip",  "size": (512, 64), "frames": 4},
        "player_ship_damage":    {"kind": "strip",  "size": (384, 64), "frames": 3},
        "player_ship_n":         {"kind": "normal", "size": (128, 64)},
    },
    "enemies": {
        "enemy_drone":   {"kind": "strip", "size": (192, 64), "frames": 3},
        "enemy_gunship": {"kind": "strip", "size": (384, 64), "frames": 3},
        "enemy_dart":    {"kind": "strip", "size": (192, 32), "frames": 3},
        "enemy_turret":  {"kind": "strip", "size": (192, 64), "frames": 3},
        "enemy_mine":    {"kind": "strip", "size": (144, 48), "frames": 3},
        "enemy_carrier": {"kind": "strip", "size": (576, 96), "frames": 3},
    },
    "bosses": {
        "boss_mid":         {"kind": "strip",  "size": (512, 192),  "frames": 2},
        "boss_final":       {"kind": "strip",  "size": (1536, 384), "frames": 3},
        "boss_final_core":  {"kind": "sprite", "size": (128, 128)},
        "boss_final_cannon": {"kind": "sprite", "size": (128, 64)},
    },
    "projectiles": {
        "bullet_vulcan":        {"kind": "sprite", "size": (32, 16)},
        "laser_pulse":          {"kind": "sprite", "size": (64, 16)},
        "laser_beam_segment":   {"kind": "beam",   "size": (64, 32)},
        "wavy_beam_segment":    {"kind": "beam",   "size": (64, 32)},
        "railgun_beam_segment": {"kind": "beam",   "size": (64, 16)},
        "lightning_segment":    {"kind": "beam",   "size": (128, 32)},
        "charge_orb":           {"kind": "strip",  "size": (192, 48), "frames": 4},
        "plasma_ball":          {"kind": "strip",  "size": (128, 32), "frames": 4},
        "missile_homing":       {"kind": "sprite", "size": (48, 24)},
        "torpedo_photon":       {"kind": "sprite", "size": (48, 48)},
        "option_orb":           {"kind": "sprite", "size": (32, 32)},
        "shield_bubble":        {"kind": "sprite", "size": (128, 128)},
        "muzzle_flash":         {"kind": "strip",  "size": (96, 32), "frames": 3},
        "enemy_bullet_small":   {"kind": "sprite", "size": (16, 16)},
        "enemy_bullet_large":   {"kind": "sprite", "size": (32, 32)},
        "enemy_needle":         {"kind": "sprite", "size": (32, 8)},
    },
    "fx": {
        "explosion_small": {"kind": "strip",  "size": (512, 64),   "frames": 8},
        "explosion_large": {"kind": "strip",  "size": (1280, 128), "frames": 10},
        "impact_spark":    {"kind": "strip",  "size": (128, 32),   "frames": 4},
        "smoke_puff":      {"kind": "strip",  "size": (384, 64),   "frames": 6},
        "shockwave_ring":  {"kind": "strip",  "size": (768, 128),  "frames": 6},
        "hit_flash":       {"kind": "sprite", "size": (64, 64)},
    },
    "pickups": {
        "powerup_capsule":   {"kind": "strip",  "size": (96, 32), "frames": 2},
        "icon_speed":        {"kind": "sprite", "size": (64, 64)},
        "icon_missile":      {"kind": "sprite", "size": (64, 64)},
        "icon_double":       {"kind": "sprite", "size": (64, 64)},
        "icon_laser":        {"kind": "sprite", "size": (64, 64)},
        "icon_option":       {"kind": "sprite", "size": (64, 64)},
        "icon_shield":       {"kind": "sprite", "size": (64, 64)},
        "icon_bomb":         {"kind": "sprite", "size": (64, 64)},
        "pickup_score_gem":  {"kind": "sprite", "size": (32, 32)},
        "pickup_extra_life": {"kind": "sprite", "size": (48, 48)},
        "pickup_chip":       {"kind": "sprite", "size": (32, 32)},
    },
    "backgrounds": {
        # stage A = level start (synthwave horizon); stage B = deeper in (core city / data storm)
        "bg_l1a_sky":  {"kind": "background", "size": (1920, 1080), "opaque_ok": True},
        "bg_l1a_far":  {"kind": "background", "size": (1920, 1080)},
        "bg_l1a_mid":  {"kind": "background", "size": (1920, 1080)},
        "bg_l1a_near": {"kind": "background", "size": (1920, 1080)},
        "bg_l1b_sky":  {"kind": "background", "size": (1920, 1080), "opaque_ok": True},
        "bg_l1b_far":  {"kind": "background", "size": (1920, 1080)},
        "bg_l1b_mid":  {"kind": "background", "size": (1920, 1080)},
        "bg_l1b_near": {"kind": "background", "size": (1920, 1080)},
    },
    "ui_hud": {
        "hud_frame":          {"kind": "overlay", "size": (1920, 1080)},
        "hud_power_bar":      {"kind": "sprite",  "size": (768, 64)},
        "hud_power_slot_lit": {"kind": "sprite",  "size": (128, 64)},
        "hud_life_icon":      {"kind": "sprite",  "size": (32, 32)},
        "hud_boss_bar_frame": {"kind": "sprite",  "size": (1024, 48)},
        "hud_boss_bar_fill":  {"kind": "beam",    "size": (64, 32)},
    },
    "ui_font": {
        "font_score":      {"kind": "font", "size": (768, 256), "cell": (48, 64),
                            "chars": "0123456789+-x.,:%!ABCDEFGHIJKLMNOPQRSTUVWXYZ"},
        "font_multiplier": {"kind": "font", "size": (576, 96), "cell": (48, 96),
                            "chars": "0123456789x+"},
    },
    "ui_cards": dict(
        [("card_frame_" + r, {"kind": "sprite", "size": (256, 384)})
         for r in ("common", "rare", "epic", "legendary")]
        + [("card_back", {"kind": "sprite", "size": (256, 384)})]
        + [("mut_" + m, {"kind": "sprite", "size": (96, 96)}) for m in (
            "spread_shot", "pierce", "ricochet", "homing", "chain_lightning", "overcharge",
            "time_slow", "magnet", "shield_regen", "extra_option", "crit", "bomb_plus",
            "wide_laser", "rapid_fire", "score_mult", "glass_cannon")]
    ),
}

# Every area also gets a contact sheet and these files.
CONTACT_SHEET = {"kind": "sheet", "size": (1280, 720)}
REQUIRED_EXTRA_FILES = ("build.py", "NOTES.md")
FONT_MAP_KEYS = ("cell", "cols", "chars")  # <font>_map.json: {"cell": [w, h], "cols": n, "chars": "..."}


def assets(area):
    table = dict(AREAS[area])
    table["contact_sheet"] = CONTACT_SHEET
    return table


def filename(name):
    return name + ".png"
