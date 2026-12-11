"""Level 1 neon synthwave look (Kyle's pick, Dec 11 2026).

Copied from the approved audition, assets/auditions/neon_synthwave/build.py.
Pure data, no bpy. Every assets/level1/<area>/build.py imports this so the
whole level shares one palette, material set, render setup and glow. Extend
it inside your own build.py (e.g. `STYLE = copy.deepcopy(neon_style.STYLE)`
then add area-specific keys); never fork the palette.
"""

STYLE = {
    "palette": {
        "void": (0.004, 0.002, 0.012, 1.0),
        "hull": (0.012, 0.006, 0.032, 1.0),
        "hull_glow": (0.10, 0.015, 0.22, 1.0),
        "cyan": (0.00, 0.92, 1.00, 1.0),
        "magenta": (1.00, 0.015, 0.72, 1.0),
        "violet": (0.46, 0.06, 1.00, 1.0),
        "orange": (1.00, 0.20, 0.025, 1.0),
        "white": (0.82, 0.96, 1.00, 1.0),
    },
    "materials": {
        "wire_radius": 0.022,
        "background_wire_radius": 0.032,
        "near_wire_radius": 0.060,
        "bevel_resolution": 1,
        "hull_metallic": 0.25,
        "hull_roughness": 0.34,
        "hull_emission": 0.22,
        "hull_alpha": 0.68,
        "wire_strength": 6.5,
        "accent_strength": 9.0,
        "fill_strength": 2.4,
        "background_strengths": {"cyan": 4.5, "magenta": 5.5, "violet": 4.0, "orange": 5.0, "white": 4.0},
        "boss_radius_scale": 1.4,
        "bullet_rim_radius": 0.028,
        "bullet_detail_radius": 0.022,
        "orb_rim_radius": 0.045,
        "orb_detail_radius": 0.025,
    },
    "shading": {
        "view_transform": "Standard",
        "look": "Medium High Contrast",
        "exposure": 0.25,
    },
    "outline": {
        "rim_scale": 1.35,
        "detail_scale": 0.72,
    },
    "render": {
        "engine": "BLENDER_EEVEE_NEXT",
        "samples": 4,
        "resolution_percentage": 100,
        "use_glare": True,
        "glare_type": "FOG_GLOW",
        "glare_quality": "LOW",
        "glare_threshold": 0.45,
        "glare_size": 6,
        "glare_mix": -0.18,
    },
    "render_scale": 1.0,
    "contact_sheet_scale": 1.25,
    "camera": {
        "distance": 18.0,
        "margin": 1.04,
        "background_width": 20.0,
        "background_height": 11.25,
        "frames": {
            "player_ship": (3.15, 1.575),
            "player_ship_thruster": (12.8, 1.6),
            "enemy_drone": (2.05, 2.05),
            "enemy_gunship": (3.35, 1.675),
            "boss_core": (4.35, 2.90),
            "bullet_player": (2.25, 1.125),
            "bullet_enemy": (1.25, 1.25),
        },
    },
    "background": {
        "horizon_z": -0.85,
        "floor_bottom": -5.35,
        "grid_step_x": 1.0,
        "sun_center": (0.0, 1.20),
        "sun_radius": 2.20,
        "sun_band_count": 8,
        "mountain_steps": 96,
    },
}
