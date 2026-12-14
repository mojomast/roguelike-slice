# Hit flash notes: levels 3-5

`build_hit_flash.py` paints three bespoke 64x64 RGBA, single-frame hit-flash
sprites. All geometry, palette entries, counts, size constants and fixed seeds
are declared in the `STYLE` and `CONTACT` blocks near the top of the script.
The renderer is pure Python standard library code: it uses deterministic
supersampled vector shapes, `random.Random` with fixed seeds, and a small PNG
writer. It does not use Blender, numpy, PIL, network access or external art.

Rebuild from the repository root:

```sh
python3 assets/level3/fx/build_hit_flash.py
```

The default output root is the repository `assets` tree. Set `HITFLASH_OUT` to
redirect a reproducibility render to another asset-tree root; the script then
writes `<root>/level3/fx/hit_flash.png`, `<root>/level4/fx/hit_flash.png`,
`<root>/level5/fx/hit_flash.png` and `<root>/level3/fx/hit_flash_contact.png`.

## Style intent

- `level3/fx/hit_flash.png` — Crimson Vein: an irregular wet blood-red burst
  with maroon outer spines, arterial-red and wet-pink tissue layers, droplets
  and a bone-ivory hot core.
- `level4/fx/hit_flash.png` — Cel Shock: a comic POW-style starburst built
  from flat cyan, magenta and yellow cel shapes with a thick near-black ink
  outline and a cream/white centre.
- `level5/fx/hit_flash.png` — Hive Forge: a hot hive-amber spark burst with
  alternating molten spikes, a chitin-framed hexagonal core and small hexagonal
  bone/amber shards with restrained teal glints.

Each sprite has exact transparent corners, a bright opaque centre and enough
silhouette contrast to read at gameplay size. `hit_flash_contact.png` shows the
three sprites side by side at nearest-neighbour 4x over both dark and mid-grey
panels.

This art ticket intentionally does not edit `data/`, `src/` or docs outside its
progress note; wiring the sprites into skin lookups is outside the ticket.
