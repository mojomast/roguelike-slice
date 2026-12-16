# Rearview expansion — enemy art

Rendered Iron Lattice, Crimson Vein, Cel Shock and Hive Forge in Blender 4.3.2. Each `assets/rearview/<level>_enemies/` includes the local build script, rebuild notes, four enemies, two shots and a contact sheet. `_enemy_studio.py` supplies the shared camera, lights, materials, procedural geometry helpers and sheet layout. Use a separate `REARVIEW_OUT` per set because all four emit the same filenames.

Visual review caught gaps along the Leech's tendrils; increased their segment count. The initial Chrome Wasp touched the image boundary and tripped the studio's crop assertion. Moved the wings inward and rendered again successfully.

Independent Pillow/NumPy checks passed on all 28 PNGs: RGBA dimensions, transparent sprite borders, centroids within 12% of center on each axis and fully opaque contact sheets. At alpha ≥128 the highest pairwise enemy silhouette IoU across all 16 was 0.756 rounded up (limit 0.86). Round and star shots occupy 55.1% and 28.8% of their respective canvases.

Pending parent verification: `tests/assets/test_rearview_<level>_enemies.py` files were not present at handoff. No Godot import or CI run in this art pass.
