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
- `StageDossier` reads the level, stage, boss phases, patterns, parts and
  spawned enemies. The locked card presents `???` and
  "Clear all 4 regions to unlock".
- `StageSelectScreen` is opened with S, LB or the STAGES button. [ and ]
  still change difficulty. Previews are `assets/ui/stage_select/level_N.jpg`.

## Tests

- `tests/levels/test_stage_campaign.gd`
- `tests/ui/test_stage_select.gd`
