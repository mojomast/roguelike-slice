"""Shared asset list for the Blender style auditions.

Single source of truth for every audition file name and pixel size. Each
style's build.py imports this (pure Python, no bpy) and the acceptance tests
read the same table, so adding an asset is one line here plus one builder
function in each style.

Names may be realigned to docs/ASSET_CONTRACT.md once that file exists.
"""

# name -> spec. kind: "sprite" (transparent background, subject centred,
# orthographic side view, facing right), "strip" (frames laid left-to-right),
# "background" (full-frame parallax layer, horizontally tileable), "sheet"
# (contact sheet, size is a minimum).
ASSETS = {
    "player_ship":           {"kind": "sprite",     "size": (128, 64)},
    "player_ship_thruster":  {"kind": "strip",      "size": (512, 64), "frames": 4},
    "enemy_drone":           {"kind": "sprite",     "size": (64, 64)},
    "enemy_gunship":         {"kind": "sprite",     "size": (128, 64)},
    "boss_core":             {"kind": "sprite",     "size": (384, 256)},
    "bullet_player":         {"kind": "sprite",     "size": (32, 16)},
    "bullet_enemy":          {"kind": "sprite",     "size": (16, 16)},
    "bg_layer_far":          {"kind": "background", "size": (1920, 1080)},
    "bg_layer_mid":          {"kind": "background", "size": (1920, 1080)},
    "bg_layer_near":         {"kind": "background", "size": (1920, 1080)},
    "contact_sheet":         {"kind": "sheet",      "size": (1280, 720)},
}

# Optional extras: written if the style supports them, checked only if present.
OPTIONAL = {
    "player_ship_n": {"kind": "normal", "size": (128, 64)},
}

# Back-to-front order; far is the only layer allowed to be fully opaque.
BACKGROUND_ORDER = ("bg_layer_far", "bg_layer_mid", "bg_layer_near")

STYLES = (
    "neon_synthwave",
    "lowpoly_flat",
    "toon_cel",
    "hardsurface_pixel",
    "biomech",
)

REQUIRED_EXTRA_FILES = ("build.py", "STYLE.md")


def filename(name):
    return name + ".png"


def size(name):
    spec = ASSETS.get(name) or OPTIONAL[name]
    return spec["size"]
