# STAGE-SELECT

Stage select on the title. Regions 1-4 start a run. The run then plays the
rest of regions 1-4 in order, wrapping, and only then region 5. Region 5 is
drawn locked and cannot be launched.

## Done

- `StageCampaign` owns the order, the title's armed start, and the ranked
  rule. Region 1 does not touch level ids, so the seeded route map matches a
  normal run. `--level=` is unchanged.
- `RunState.campaign_start` is optional on the snapshot. Missing means 1.
- Ranked: a region-1 run uses the old rule (difficulty and continues). A
  start at region 2, 3 or 4 posts a ranked score only when the run clears
  all five sectors.
- `StageBriefing` holds a tagline and a short mission briefing per region,
  written from that level's real places, boss and enemies. Region 5's copy
  stays in the file and is withheld by `presented()` until the region is
  selectable.
- `StageDossier` builds recon (3-4 real spawns, each with a one-line note
  from behavior, shield, spawns and splits), hazard chips (mid-boss, typing
  approach, a real set piece or front shield), boss phases and a weak-point
  line. The locked card presents `CLASSIFIED`, `???` and
  "Clear all 4 regions to unlock".
- `StageSelectScreen` is opened with S, LB or the STAGES button. Q/E and the
  shoulder buttons switch Briefing, Recon and Boss. [ and ] still change
  difficulty. Recon and boss sprites step through the level art strip with
  `SkinnedSprite.frame_at`. Previews are HUD-free
  `assets/ui/stage_select/level_N.webp`.

## Tests

- `tests/levels/test_stage_campaign.gd`
- `tests/ui/test_stage_select.gd` (facts, lock, and each tab at 1280, 1600
  and 1920)
