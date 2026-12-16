# Rearview Cel Shock — art handoff

Rendered all 11 deliverables in `assets/rearview/cel_shock/` with Blender 4.3.2
on CPU. `NOTES.md` records camera widths, depth spacing and rebuild instructions.
The sheet shows the re-imported GLB, six alternating billboards at 4–24 units,
the dusk vista, both obstacles and mirrored signs.

The first proof looked washed out because PNG samples were encoded twice. The
builder now converts sRGB samples to linear before composing. Re-rendered and
visually checked the corrected sheet.

`REARVIEW_SKIP_RENDER=1 python3 -B -m unittest tests.assets.test_rearview_cel_shock -v`
passed both tests on the final files. No outstanding art blockers. Integration,
independent review and CI remain with the parent project.
