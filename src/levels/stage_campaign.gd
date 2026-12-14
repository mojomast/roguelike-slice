class_name StageCampaign
extends RefCounted
## Play order when a run starts from the stage select.
##
## Region 1 is the shipped campaign: level_1 through level_5, and the seeded
## route map is built exactly as before. Regions 2-4 rotate the first four
## levels and always leave the finale last, so stage 5 is reached only after
## every earlier region has been cleared. `--level=` is a different switch:
## it still shifts LevelLibrary.for_sector and then repeats the last level.

const PLAYABLE := 4
## Armed from the title. -1 means "use the controller's previous start"
## so Retry keeps the region and a normal START RUN can arm 1 explicitly.
static var _armed := -1


static func clamp_start(stage: int) -> int:
	if stage >= 2 and stage <= PLAYABLE:
		return stage
	return 1


static func arm(stage: int) -> void:
	_armed = clamp_start(stage)


static func disarm() -> void:
	_armed = -1


## `fallback` is the start used when nothing was armed (retry, new seed).
static func take_pending(fallback: int) -> int:
	var start := clamp_start(fallback)
	if _armed >= 1:
		start = _armed
	_armed = -1
	return start


## Level ids for a 1-based start. The last entry is always the finale.
static func order_for(start_stage: int) -> Array[StringName]:
	var levels := LevelLibrary.all()
	var out: Array[StringName] = []
	if levels.is_empty():
		return out
	if levels.size() == 1:
		out.append(levels[0].id)
		return out
	var rotating: Array[LevelDef] = []
	for i in levels.size() - 1:
		rotating.append(levels[i])
	var finale: LevelDef = levels[levels.size() - 1]
	var count := rotating.size()
	var start := clamp_start(start_stage) - 1
	if start >= count:
		start = 0
	for i in count:
		out.append(rotating[(start + i) % count].id)
	out.append(finale.id)
	return out


static func level_id_for_column(start_stage: int, column: int) -> StringName:
	var order := order_for(start_stage)
	if order.is_empty():
		return &""
	if column < 0:
		return order[0]
	if column >= order.size():
		return order[order.size() - 1]
	return order[column]


## Ranked boards. A region-1 run keeps today's rule (difficulty and continues).
## A later start posts a ranked score only when the run clears every sector,
## which is the only way to have beaten all four regions and the finale.
static func score_is_ranked(campaign_start: int, won: bool, difficulty_id: int, used_continue: bool) -> bool:
	if used_continue or not DifficultyLevel.ranked(difficulty_id):
		return false
	if clamp_start(campaign_start) <= 1:
		return true
	return won
