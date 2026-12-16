# Evolution archetype projectile sprites

Side-view projectile and effect sprites for the four gameplay-evolution proof archetypes. They are original procedural art for Shotty Pew Pew 2, built in the same neon synthwave palette as the rest of level 1: transparent black space, cyan/white player energy, violet glass, magenta accents and hot orange solar plasma.

## Designs

- `arch_mirror_shard.png` (64x64): Mirror Engine counter-volley shard. A compact, filled crystalline cluster with broad polygonal faces, cyan rim light, white facet seams and a small magenta captured round embedded in the centre. The compact octagonal silhouette is intentional: it must read as a captured object rather than a thin needle.
- `arch_solar_lance_beam.png` (256x32): Solar Lance sustained beam body. A continuous orange/white horizontal lane with cyan edge energy and three-period braided magenta filaments. The left and right RGBA columns match exactly so the body tiles seamlessly.
- `arch_solar_lance_charge.png` (128x128): Solar Lance charge-up flare. A four-point corona stretched along the committed horizontal firing line, with dashed cyan/magenta containment rings and a hot white core.
- `arch_graviton_well.png` (256x256): Graviton Well anomaly. A dark violet disc with a transparent black core, dashed event-horizon rings and cyan/violet logarithmic arms spiralling inward.
- `arch_chrono_echo.png` (96x48): Chrono Fracture echo bolt. Three offset temporal copies of one dart: violet and magenta ghosted afterimages followed by the brighter cyan live copy. Broken tick trails keep it distinct from the continuous Solar Lance beam.
- `arch_contact_sheet.png` (1280x720): opaque review sheet placing the archetype sprites beside the existing `player_ship.png` and `bullet_vulcan.png` reference art.

The five gameplay sprites have transparent corners, exact contract sizes, and file sizes far below 1.5 MB. They are static source sprites; gameplay animation can rotate, pulse or layer them later without changing these files.

## Re-render

From the repository root:

```sh
blender -b --factory-startup -noaudio -P assets/level1/projectiles/arch_build.py
```

The script is deterministic and uses only Blender, numpy and the shared level 1 neon palette. Set `ARCH_OUT` to write the PNGs somewhere else. Do not edit the older `build.py`; it owns the original level 1 projectile set.

## Validate committed PNGs without Blender

```sh
REARVIEW_SKIP_RENDER=1 timeout 900 python3 -m unittest tests.assets.test_archetype_projectiles -v
```

Without `REARVIEW_SKIP_RENDER=1`, the unittest re-renders into a temporary directory and validates those files instead.
