# Rear-view weapon identity effects

EVO-ART-3E supplies original Program A/H weapon-identity sprites for the
rear-camera Neon Reef mode. The art is procedural and generated entirely by
`build.py`; no external textures, fonts, models, reference images or network
inputs are used. The palette inherits the game's neon synthwave palette from
`assets/level1/_shared/neon_style.py`, with only small weapon-specific deep
violet and solar gold additions inside the script.

## Outputs

- `mirror_engine_orbit.png` — 256x256 RGBA crystalline captured-shard orbit.
  The silhouette is a shallow, tilted ellipse of separated kite-like mirror
  shards around an open centre. Cyan, violet and magenta facets indicate the
  stored projectile reflections; the white facet lines are shape cues rather
  than the primary identifier.
- `solar_lance_beam.png` — 128x512 RGBA additive beam body. The phase pattern
  has an integer number of vertical periods, so the bottom edge continues into
  the top edge when tiled. Its silhouette is a narrow committed lance with a
  hot white-orange core, periodic gold pressure bands and paired helical
  filaments.
- `solar_lance_beam_end.png` — 256x256 RGBA impact flare. A compact white-hot
  centre, orange cardinal rays, weaker diagonal rays and a violet/magenta
  pressure ring separate the endpoint from the beam body.
- `graviton_well_core.png` — 256x256 RGBA inward-spiralling gravity anomaly.
  The disc is intentionally dark violet at the event horizon, with cyan and
  magenta logarithmic spiral lanes falling inward and a thin white rim for
  readability against the tunnel.
- `graviton_well_ring.png` — 512x512 RGBA distortion ring. The silhouette is a
  large continuous rippled annulus with offset cyan/magenta chromatic shells
  and eight short distortion glints. Its centre remains transparent.
- `chrono_fracture_echo.png` — 256x256 RGBA ghosted player-bolt afterimage.
  Four offset copies of the same pointed neon bolt step backwards along the
  firing axis; older echoes lose opacity, shift through cyan/violet/magenta,
  and pick up time-combed slicing.
- `contact_sheet.png` — 1280x720 opaque review composite. It places the beam,
  mirror orbit, gravity core/ring and chrono echoes over the existing Neon
  Reef tunnel vista together with the approved rear-view ship.

## Silhouette design

Colour is only a secondary cue. Mirror Engine is sparse crystalline fragments
on a tilted orbit; Solar Lance is a long narrow vertical strip with a separate
radial impact star; Graviton Well is a continuous circular annulus plus a
compact dark spiral core; Chrono Fracture is a diagonal sequence of repeated
pointed bolts. The Python acceptance test measures alpha-mask separation for
the four archetype representatives after aspect-preserving normalization.

## Re-render

From the repository root:

```sh
blender -b --factory-startup -noaudio -P assets/rearview/weapons/build.py
```

Set `REARVIEW_OUT` to redirect all generated files to another folder. Run the
acceptance test with:

```sh
timeout 900 python3 -m unittest tests.assets.test_rearview_weapon_fx -v
```

The test normally rebuilds into a temporary directory. To validate the
committed PNGs on a machine without Blender, use `REARVIEW_SKIP_RENDER=1`.
