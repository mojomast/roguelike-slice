# Rear-view expansion: alternate routes and acceptance

Rendered the freight lock, clot passage, misprint chute and coolant return
with Blender 4.3.2. Each has two ribs, two hazards, a vista and a sheet.
For comparisons, `REARVIEW_MAIN_ROOT` pointed at the read-only art from
`d6957d4`. The matching main sets are absent from the base commit. The
route tests also carry rounded-down reference luminances for standalone use.

Added shared stdlib checks and 16 unittest modules. The initial corner
checks found full-bleed fork gates and one parallax plate. Bevelled the
outer edges, rebuilt the four branches and passed all 12 branch tests.
All 48 new checks and the four ship/Neon Reef regression checks passed with
`REARVIEW_SKIP_RENDER=1`. Gameplay integration and in-engine review remain
outside the art ticket.
